import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'background/notifier.dart';
import 'core/config.dart';
import 'core/theme.dart';
import 'state/providers.dart';
import 'ui/onboarding.dart';
import 'ui/shell.dart';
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

/// Uygulamanın kökü: sekmeler ve (ilk açılışta) tanıtım ekranı.
class RootScreen extends ConsumerStatefulWidget {
  const RootScreen({super.key});

  @override
  ConsumerState<RootScreen> createState() => _RootScreenState();
}

class _RootScreenState extends ConsumerState<RootScreen> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    PhoneNotifications.opened.addListener(_openFromNotification);
    // Uygulama öne gelince arka planda eklenen bildirimler listeye yansısın.
    _lifecycle = AppLifecycleListener(
      onResume: () async {
        await ref.read(sharedPreferencesProvider).reload();
        ref.read(notificationsProvider.notifier).reload();
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _openFromNotification());
  }

  @override
  void dispose() {
    PhoneNotifications.opened.removeListener(_openFromNotification);
    _lifecycle.dispose();
    super.dispose();
  }

  /// Telefon bildirimine dokunulduysa haberi açar (akış henüz yüklenmediyse yüklenince).
  void _openFromNotification() {
    final id = PhoneNotifications.opened.value;
    if (id == null || !mounted) return;
    final item = ref.read(articlesProvider).where((n) => n.id == id).firstOrNull;
    if (item == null) return;
    PhoneNotifications.opened.value = null;
    ref.read(notificationsProvider.notifier).markRead(id);
    ref.read(navProvider.notifier).openDetail(item);
  }

  @override
  Widget build(BuildContext context) {
    // Yeni önemli gelişmeler bildirim listesine eklenir.
    ref.listen(newsProvider, (previous, next) {
      final items = next.value?.data.items;
      if (items != null) ref.read(notificationsProvider.notifier).sync(items, ref.read(clockProvider)());
    });
    ref.listen(articlesProvider, (previous, next) => _openFromNotification());
    final onboarded = ref.watch(settingsProvider.select((s) => s.onboardingSeen));
    return Stack(
      children: [
        const AppShell(),
        if (!onboarded) const Positioned.fill(child: OnboardingScreen()),
      ],
    );
  }
}
