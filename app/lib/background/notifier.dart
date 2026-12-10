import 'dart:async';
import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../core/config.dart';
import '../data/data_source.dart';
import '../state/providers.dart';

/// Telefon bildirimleri. Seçili alanlara gelen yeni haberlerden bildirim tercihine uyanlar (alan başına Tümü / Önemli /
/// Kapalı, Siber Güvenlik'te kritik açık uyarıları; bkz. NotificationPrefs), uygulamadaki bildirim listesine eklenir ve
/// telefona da SMS gibi bildirim olarak gelir: uygulama açıkken akış yenilenince, uygulama kapalıyken de yarım saatte
/// bir (Android'in uygun gördüğü zamanda, internet varken) arka planda denetlenir. Bir denetimde çok haber gelirse en
/// yeni üçü ayrı ayrı, kalanı "N yeni haber daha" özetiyle tek grupta gösterilir. Haber bildiriminin başlığı haberin
/// başlığı, metni tek satırlık özeti; alanın adı küçük yazıyla (Android `subText`) üstte görünür. İzin, tanıtım ve
/// tercihler bitince bir kez istenir; Ayarlar → "Bildirimler" satırından ve telefonun ayarlarından da açılıp
/// kapatılır. Bildirimler kilit ekranında da görünür (telefonun kilit ekranı ayarı izin veriyorsa; kullanıcı orada
/// gizleyebilir).
///
/// Not: Bildirim simgesi (`ic_notification`) Dart kodunda yalnızca adıyla geçtiği için yayın derlemesindeki kaynak
/// küçültme onu silebilir; silinirse eklenti başlatılamaz ve hiçbir bildirim gelmez. Bu yüzden simge
/// `res/raw/keep.xml` ile korunur ve CI, yayın APK'sında simgenin durduğunu denetler.
abstract final class PhoneNotifications {
  static const syncTask = 'techpulse-akis-denetimi';
  static const syncInterval = Duration(minutes: 30);

  /// Bildirimler SMS gibi ekranın üstünde belirsin diye kanal yüksek önemdedir. Android var olan bir kanalın önemini
  /// sonradan değiştirmediği için yeni bir kanal kullanılır; önceki sürümün kanalı ("Önemli gelişmeler") silinir.
  static const _channelId = 'yeni-haberler';
  static const _oldChannelId = 'onemli-gelismeler';

  static final _plugin = FlutterLocalNotificationsPlugin();

  /// Bildirime dokunulunca açılacak haberin kimliği.
  static final ValueNotifier<String?> opened = ValueNotifier(null);

  static const _groupKey = 'com.techpulse.techpulse.HABERLER';

  /// Bir denetimde tek tek gösterilen en fazla bildirim; fazlası özet bildirimde toplanır.
  static const maxSingle = 3;

  /// [subText]: bildirimin üst satırında küçük yazıyla gösterilen ek bilgi (haberin alanı).
  static AndroidNotificationDetails _android({StyleInformation? style, bool summary = false, String? subText}) =>
      AndroidNotificationDetails(
        _channelId,
        'Yeni haberler',
        channelDescription: 'Seçtiğiniz alanlardaki yeni teknoloji haberleri ve yazıları',
        importance: Importance.high,
        priority: Priority.high,
        icon: 'ic_notification',
        color: const Color(0xFF121833),
        groupKey: _groupKey,
        setAsGroupSummary: summary,
        styleInformation: style,
        subText: subText,
        visibility: NotificationVisibility.public,
      );

  static const _channel = AndroidNotificationChannel(
    _channelId,
    'Yeni haberler',
    description: 'Seçtiğiniz alanlardaki yeni teknoloji haberleri ve yazıları',
    importance: Importance.high,
  );

  static AndroidFlutterLocalNotificationsPlugin? get _androidPlugin =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  static bool _foregroundReady = false;

  static Future<void> _initPlugin({void Function(NotificationResponse)? onTap}) async {
    await _plugin.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('ic_notification')),
      onDidReceiveNotificationResponse: onTap,
    );
  }

  /// Uygulama açıkken eklentiyi (dokunma olayıyla birlikte) bir kez başlatır.
  static Future<void> _ensureForeground() async {
    if (_foregroundReady) return;
    await _initPlugin(onTap: (r) => opened.value = r.payload);
    _foregroundReady = true;
  }

  /// Android 13 ve sonrasında bildirim iznini ister (uygulama ilk açıldığında).
  static Future<bool> requestPermission() async {
    try {
      await _ensureForeground();
      return await _androidPlugin?.requestNotificationsPermission() ?? false;
    } catch (error) {
      debugPrint('Bildirim izni istenemedi: $error');
      return false;
    }
  }

  /// Telefonun bu uygulamanın bildirimlerine izin verip vermediği; bilinemiyorsa (test, Android dışı) null.
  static Future<bool?> enabled() async {
    try {
      return await _androidPlugin?.areNotificationsEnabled();
    } catch (_) {
      return null;
    }
  }

  /// Telefonun bu uygulama için bildirim ayarlarını açar (açma/kapatma, kilit ekranında gösterme, ses).
  static Future<bool> openSettings() async {
    try {
      return await _androidPlugin?.openAppNotificationSettings() ?? false;
    } catch (error) {
      debugPrint('Bildirim ayarları açılamadı: $error');
      return false;
    }
  }

  /// Uygulama açıkken listeye eklenen yeni bildirimleri telefona da gönderir.
  static Future<void> showAll(List<AppNotification> list) async {
    if (list.isEmpty) return;
    try {
      await _ensureForeground();
      await _showBatch(list);
    } catch (error) {
      debugPrint('Bildirim gösterilemedi: $error');
    }
  }

  /// En yeni [maxSingle] haber ayrı ayrı; fazlası varsa grup özeti ("N yeni haber daha") de gösterilir.
  static Future<void> _showBatch(List<AppNotification> list) async {
    // Güvenlik uyarıları ayrı bildirim olarak önce gösterilir; sonra en yeni haberler.
    final sorted = [...list]
      ..sort((a, b) {
        if (a.isSecurityAlert != b.isSecurityAlert) return a.isSecurityAlert ? -1 : 1;
        return b.publishedAt.compareTo(a.publishedAt);
      });
    for (final n in sorted.take(maxSingle).toList().reversed) {
      await _plugin.show(
        id: n.id.hashCode & 0x7fffffff,
        title: n.heading,
        body: n.body,
        notificationDetails: NotificationDetails(
          android: _android(style: BigTextStyleInformation(n.body), subText: n.subText),
        ),
        payload: n.id,
      );
    }
    if (sorted.length > maxSingle) {
      final rest = sorted.length - maxSingle;
      await _plugin.show(
        id: 0x5ec0de,
        title: 'TechPulse',
        body: '$rest yeni haber daha',
        notificationDetails: NotificationDetails(
          android: _android(
            summary: true,
            // Satırlarda haberin başlığı (güvenlik uyarısında uyarı türü ve açığın adı) gösterilir, alan adı değil.
            style: InboxStyleInformation(
              [for (final n in sorted.take(6)) n.title],
              contentTitle: '${sorted.length} yeni haber',
              summaryText: 'Seçtiğiniz alanlar',
            ),
          ),
        ),
      );
    }
  }

  /// Uygulama açılırken: bildirime dokunma olayları ve arka plan görevi kaydı. Hata uygulamayı durdurmaz.
  static Future<void> start() async {
    try {
      await _ensureForeground();
      final android = _androidPlugin;
      await android?.deleteNotificationChannel(channelId: _oldChannelId);
      // Kanal baştan oluşturulur: telefonun ayarlarında "Yeni haberler" türü ilk bildirimden önce de görünür.
      await android?.createNotificationChannel(_channel);
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) opened.value = launch!.notificationResponse?.payload;
    } catch (error) {
      debugPrint('Telefon bildirimleri başlatılamadı: $error');
    }
    // Arka plan görevi bildirim eklentisinden bağımsız kaydedilir; biri hata verirse öteki yine çalışır.
    try {
      await Workmanager().initialize(callbackDispatcher);
      // Uygulama kapalıyken de yarım saatte bir denetlenir; önceki sürümlerden kalan saatlik görev yenisiyle
      // güncellenir.
      await Workmanager().registerPeriodicTask(
        syncTask,
        syncTask,
        frequency: syncInterval,
        constraints: Constraints(networkType: NetworkType.connected),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
      );
    } catch (error) {
      debugPrint('Arka plan denetimi kaydedilemedi: $error');
    }
  }

  /// Arka plan görevi: akışı indirir, seçili alanlardaki yeni haberleri listeye ekler ve telefona bildirir.
  /// Tanıtım ve tercihler tamamlanmadan bildirim gönderilmez.
  static Future<void> runSync() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    if (prefs.getString(PrefKeys.onboardingSeen) != '1') return;
    final body = await HttpDataSource(baseUrl: AppConfig.apiBaseUrl).getText('news.json');
    final added = addNotifications(prefs, parseNews(body).items, DateTime.now());
    if (added.isEmpty) return;
    await _initPlugin();
    await _showBatch(added);
  }
}

@pragma('vm:entry-point')
void callbackDispatcher() {
  // Arka plan yalıtımında eklentilerin (ayarlar, bildirimler) kayıtlı olduğundan emin ol.
  DartPluginRegistrant.ensureInitialized();
  // Arka plan yalıtımında da biçimler Türkçe (telefonun dilinden bağımsız; bkz. main.dart).
  Intl.defaultLocale = 'tr';
  Workmanager().executeTask((task, inputData) async {
    try {
      await PhoneNotifications.runSync();
    } catch (error) {
      debugPrint('Arka plan denetimi başarısız: $error');
    }
    return true;
  });
}
