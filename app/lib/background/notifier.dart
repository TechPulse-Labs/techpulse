import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../core/areas.dart';
import '../core/config.dart';
import '../data/data_source.dart';
import '../state/providers.dart';

/// Telefon bildirimleri. Uygulama kapalıyken de saatte bir (Android'in uygun gördüğü zamanda, internet varken)
/// akış denetlenir; seçili alanlarda yeni önemli gelişme varsa bildirim gösterilir ve uygulamadaki bildirim
/// listesine eklenir. Bildirimler telefonun ayarlarından açılır ya da kapatılır; uygulama izin istemez.
abstract final class PhoneNotifications {
  static const syncTask = 'techpulse-akis-denetimi';
  static const _channelId = 'onemli-gelismeler';

  static final _plugin = FlutterLocalNotificationsPlugin();

  /// Bildirime dokunulunca açılacak haberin kimliği.
  static final ValueNotifier<String?> opened = ValueNotifier(null);

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      'Önemli gelişmeler',
      channelDescription: 'Seçtiğiniz alanlardaki önemli teknoloji gelişmeleri',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
      icon: 'ic_notification',
      color: Color(0xFF121833),
    ),
  );

  static Future<void> _initPlugin({void Function(NotificationResponse)? onTap}) async {
    await _plugin.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('ic_notification')),
      onDidReceiveNotificationResponse: onTap,
    );
  }

  /// Uygulama açılırken: bildirime dokunma olayları ve arka plan görevi kaydı. Hata uygulamayı durdurmaz.
  static Future<void> start() async {
    try {
      await _initPlugin(onTap: (r) => opened.value = r.payload);
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) opened.value = launch!.notificationResponse?.payload;
      await Workmanager().initialize(callbackDispatcher);
      await Workmanager().registerPeriodicTask(
        syncTask,
        syncTask,
        frequency: const Duration(hours: 1),
        constraints: Constraints(networkType: NetworkType.connected),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
      );
    } catch (error) {
      debugPrint('Telefon bildirimleri başlatılamadı: $error');
    }
  }

  /// Arka plan görevi: akışı indirir, yeni önemli gelişmeleri listeye ekler, seçili alanlardakiler için en fazla
  /// üç bildirim gösterir.
  static Future<void> runSync() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final body = await HttpDataSource(baseUrl: AppConfig.apiBaseUrl).getText('news.json');
    final added = addNotifications(prefs, parseNews(body).items, DateTime.now());
    if (added.isEmpty) return;
    final stored = prefs.getStringList(PrefKeys.interests);
    final interests = stored == null ? Area.defaultInterests : stored.map(Area.fromId).whereType<Area>().toList();
    final relevant = added.where((n) => interests.isEmpty || interests.contains(n.area)).take(3).toList();
    if (relevant.isEmpty) return;
    await _initPlugin();
    for (final n in relevant) {
      await _plugin.show(
        id: n.id.hashCode & 0x7fffffff,
        title: n.area.label,
        body: n.title,
        notificationDetails: _details,
        payload: n.id,
      );
    }
  }
}

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      await PhoneNotifications.runSync();
    } catch (error) {
      debugPrint('Arka plan denetimi başarısız: $error');
    }
    return true;
  });
}
