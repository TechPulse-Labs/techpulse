import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'background/notifier.dart';
import 'core/config.dart';
import 'core/platform_bridge.dart';
import 'core/theme.dart';
import 'core/update_check.dart';
import 'state/article_opener.dart';
import 'state/providers.dart';
import 'ui/onboarding.dart';
import 'ui/shell.dart';
import 'ui/splash.dart';
import 'ui/update_sheet.dart';
import 'ui/widgets/sheet.dart';

class TechPulseApp extends ConsumerWidget {
  const TechPulseApp({super.key, this.home});

  /// Testlerde belirli bir ekranı doğrudan açmak için.
  final Widget? home;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(settingsProvider.select((s) => s.themeMode));
    final font = ref.watch(settingsProvider.select((s) => s.font));
    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(TpColors.light),
      darkTheme: buildTheme(TpColors.darkPalette),
      themeMode: themeMode,
      locale: const Locale('tr', 'TR'),
      supportedLocales: const [Locale('tr', 'TR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) {
        final dark = Theme.of(context).brightness == Brightness.dark;
        final colors = dark ? TpColors.darkPalette : TpColors.light;
        final media = MediaQuery.of(context);
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: overlayStyle(colors),
          child: MediaQuery(
            // Sistem yazı boyutu büyütülmüşse tasarım bozulmasın diye en fazla %20.
            data: media.copyWith(textScaler: media.textScaler.clamp(maxScaleFactor: 1.2)),
            child: Tp(
              c: colors,
              root: font.root,
              child: Stack(children: [child ?? const SizedBox.shrink(), const ToastLayer()]),
            ),
          ),
        );
      },
      home: home ?? const RootScreen(),
    );
  }
}

/// Uygulamanın kökü: açılış ekranı, (ilk açılışta) tanıtım ve tercihler, sekmeler. Bildirime dokununca ya da
/// paylaşılan bir haber bağlantısıyla açılınca önce açılış ekranı görünür, ardından haber açılır.
class RootScreen extends ConsumerStatefulWidget {
  const RootScreen({super.key});

  @override
  ConsumerState<RootScreen> createState() => _RootScreenState();
}

class _RootScreenState extends ConsumerState<RootScreen> {
  late final AppLifecycleListener _lifecycle;

  /// Açılış ekranı görünüyor mu?
  bool _splash = true;
  bool _minimumPassed = false;
  bool _dataReady = false;
  Timer? _minimumTimer;
  Timer? _maximumTimer;
  ProviderSubscription<AsyncValue<Object?>>? _firstData;

  /// Açılmayı bekleyen haber (bildirim ya da bağlantı) ve açılırken gösterilen kısa açılış ekranı.
  String? _pendingId;
  bool _opening = false;

  /// Açılış ekranı solarken de çizilsin diye ağaçta kalır; solma bitince kaldırılır.
  bool _splashMounted = true;
  Timer? _fadeTimer;

  @override
  void initState() {
    super.initState();
    _minimumTimer = Timer(AppConfig.splashMinimum, () {
      _minimumPassed = true;
      _maybeFinishSplash();
    });
    // Veri gelmese de açılış ekranı en fazla 3,5 saniye kalır (çevrimdışı açılış).
    _maximumTimer = Timer(const Duration(milliseconds: 3500), () {
      _minimumPassed = true;
      _dataReady = true;
      _maybeFinishSplash();
    });
    _firstData = ref.listenManual<AsyncValue<Object?>>(newsProvider, (_, next) {
      if (next.hasValue || next.hasError) {
        _dataReady = true;
        _maybeFinishSplash();
      }
    }, fireImmediately: true);

    PhoneNotifications.opened.addListener(_onNotification);
    PlatformBridge.link.addListener(_onLink);
    unawaited(PlatformBridge.start());
    // Uygulama öne gelince arka planda eklenen bildirimler listeye yansısın.
    _lifecycle = AppLifecycleListener(
      onResume: () async {
        await ref.read(sharedPreferencesProvider).reload();
        ref.read(notificationsProvider.notifier).reload();
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _onNotification();
      _onLink();
    });
  }

  @override
  void dispose() {
    _minimumTimer?.cancel();
    _maximumTimer?.cancel();
    _fadeTimer?.cancel();
    _openTimer?.cancel();
    _firstData?.close();
    PhoneNotifications.opened.removeListener(_onNotification);
    PlatformBridge.link.removeListener(_onLink);
    _lifecycle.dispose();
    super.dispose();
  }

  void _maybeFinishSplash() {
    if (!mounted || !_splash || !_minimumPassed || !_dataReady) return;
    _maximumTimer?.cancel();
    setState(() => _splash = false);
    _scheduleUnmount();
    _openPending();
    // Tanıtım daha önce bittiyse izin hemen sorulur; ilk açılışta ise tercihler kaydedilince (bkz. _onPreferencesSaved),
    // tanıtım bildirimleri anlattıktan sonra sorulur.
    if (ref.read(settingsProvider).onboardingSeen) _askNotificationPermissionOnce();
    unawaited(_checkForUpdate());
  }

  /// Yeni sürüm varsa (tanıtım bittiyse ve bir haber açılmıyorsa) "Yeni sürüm var" penceresi gösterilir.
  Future<void> _checkForUpdate() async {
    final build = await UpdateCheck.check(ref.read(sharedPreferencesProvider));
    if (build == null || !mounted || !ref.read(settingsProvider).onboardingSeen || _pendingId != null) return;
    await showUpdateSheet(context, build);
  }

  /// Bildirim izni bir kez istenir (tanıtım ve tercihler bittikten sonra); Android 13 ve sonrasında sistemin
  /// "Bildirimlere izin verilsin mi?" penceresi çıkar. Sonradan Ayarlar → "Telefon bildirimleri"nden açılabilir.
  void _askNotificationPermissionOnce() {
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs.getBool(PrefKeys.notificationPermissionAsked) == true) return;
    unawaited(prefs.setBool(PrefKeys.notificationPermissionAsked, true));
    unawaited(PhoneNotifications.requestPermission());
  }

  void _scheduleUnmount() {
    _fadeTimer?.cancel();
    _fadeTimer = Timer(const Duration(milliseconds: 400), () {
      if (mounted && !_splash && !_opening) setState(() => _splashMounted = false);
    });
  }

  Timer? _openTimer;

  void _onNotification() {
    final id = PhoneNotifications.opened.value;
    if (id == null) return;
    PhoneNotifications.opened.value = null;
    ref.read(notificationsProvider.notifier).markRead(id);
    _queue(id);
  }

  void _onLink() {
    final url = PlatformBridge.link.value;
    if (url == null) return;
    PlatformBridge.link.value = null;
    final id = PlatformBridge.articleId(url);
    if (id != null) _queue(id);
  }

  /// Haberi açılacaklar sırasına koyar. Uygulama zaten açıksa kısa bir açılış ekranı gösterilir (en az ~1 sn).
  void _queue(String id) {
    if (!mounted) return;
    _pendingId = id;
    if (_splash) return; // açılış ekranı bitince açılır
    setState(() {
      _opening = true;
      _splashMounted = true;
    });
    _openTimer?.cancel();
    _openTimer = Timer(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      setState(() => _opening = false);
      _scheduleUnmount();
      _openPending();
    });
  }

  Future<void> _openPending() async {
    final id = _pendingId;
    if (id == null || !mounted || !ref.read(settingsProvider).onboardingSeen) return;
    _pendingId = null;
    final opened = await openArticleById(ref, id);
    if (!opened && mounted) {
      ref.read(toastProvider.notifier).show('Haber bulunamadı; akıştan ve arşivden kaldırılmış olabilir.');
    }
  }

  /// Tercihler kaydedilince: bildirim listesi seçilen alanlara göre başlatılır (ilk listede telefona bildirim
  /// gönderilmez) ve bekleyen haber varsa açılır.
  void _onPreferencesSaved() {
    final items = ref.read(newsProvider).value?.data.items;
    if (items != null) ref.read(notificationsProvider.notifier).sync(items, ref.read(clockProvider)());
    _askNotificationPermissionOnce();
    _openPending();
  }

  @override
  Widget build(BuildContext context) {
    // Tanıtım ve tercihler tamamlandıktan sonra seçili alanlara gelen yeni haberler bildirim listesine eklenir ve
    // (izin verildiyse) telefona da bildirim olarak gelir.
    ref.listen(newsProvider, (previous, next) {
      final items = next.value?.data.items;
      if (items == null || !ref.read(settingsProvider).onboardingSeen) return;
      final added = ref.read(notificationsProvider.notifier).sync(items, ref.read(clockProvider)());
      if (added.isNotEmpty) unawaited(PhoneNotifications.showAll(added));
    });
    final onboarded = ref.watch(settingsProvider.select((s) => s.onboardingSeen));
    final showSplash = _splash || _opening;
    return Stack(
      children: [
        // Üstte açılış ekranı ya da tanıtım varken alttaki görünmeyen ekran erişilebilirlik ağacından çıkarılır:
        // ekran okuyucu (TalkBack) onu okumaz ve odaklanamaz.
        ExcludeSemantics(excluding: !onboarded || showSplash, child: const AppShell()),
        if (!onboarded)
          Positioned.fill(
            child: ExcludeSemantics(
              excluding: showSplash,
              child: OnboardingFlow(onSaved: _onPreferencesSaved),
            ),
          ),
        Positioned.fill(
          child: IgnorePointer(
            ignoring: !showSplash,
            child: AnimatedOpacity(
              opacity: showSplash ? 1 : 0,
              duration: Duration(milliseconds: showSplash ? 0 : 350),
              curve: Curves.easeOut,
              child: _splashMounted ? const SplashScreen() : const SizedBox.shrink(),
            ),
          ),
        ),
      ],
    );
  }
}
