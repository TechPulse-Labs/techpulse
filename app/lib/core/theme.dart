import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'areas.dart';

/// TechPulse imza paleti "Prussian & Pudra". Değerler arayüz prototipindeki CSS değişkenleriyle birebir aynıdır
/// (`--bg-app`, `--bg-card`, `--accent` …). Açık ve koyu tema ayrı tanımlıdır.
@immutable
class TpColors {
  const TpColors({
    required this.dark,
    required this.bgApp,
    required this.bgCard,
    required this.bgSubtle,
    required this.border,
    required this.textMain,
    required this.textMuted,
    required this.textBody,
    required this.accent,
    required this.accentSoft,
    required this.accentBorder,
    required this.accentContrast,
    required this.danger,
    required this.areas,
  });

  final bool dark;
  final Color bgApp;
  final Color bgCard;
  final Color bgSubtle;
  final Color border;
  final Color textMain;
  final Color textMuted;

  /// Haber metninin paragraf rengi: okumayı yormayan, ikincil yazılardan belirgin koyu ton.
  final Color textBody;
  final Color accent;
  final Color accentSoft;
  final Color accentBorder;

  /// `bg-accent` üzerindeki yazı rengi (prototipte `.bg-accent.text-white`).
  final Color accentContrast;
  final Color danger;
  final Map<Area, AreaColors> areas;

  /// Tailwind `text-red-600` / `text-red-500`.
  Color get red600 => const Color(0xFFDC2626);
  Color get red500 => const Color(0xFFEF4444);

  /// `bg-neutral-400/40` (kapalı anahtar, tutamak).
  Color get neutral400a40 => const Color(0x66A3A3A3);

  /// `bg-neutral-900` (görsel yüklenirken arka plan).
  Color get neutral900 => const Color(0xFF171717);

  /// Logodaki "Pulse" rengi.
  Color get pulse => dark ? const Color(0xFFD9BFA9) : const Color(0xFF8C766B);

  /// Tanıtım ekranındaki "Tech" rengi.
  Color get tech => dark ? const Color(0xFFF8F3F0) : const Color(0xFF121833);

  AreaColors area(Area a) => areas[a]!;

  static const light = TpColors(
    dark: false,
    bgApp: Color(0xFFFBF9F7),
    bgCard: Color(0xFFFFFFFF),
    bgSubtle: Color(0xFFF5EFEA),
    border: Color(0xFFE7DDD6),
    textMain: Color(0xFF121833),
    // Yazılar bir-iki ton koyulaştırıldı (eskiden #5C5452): daha net, okunması daha kolay.
    textMuted: Color(0xFF433C3A),
    textBody: Color(0xFF231E1D),
    accent: Color(0xFF121833),
    accentSoft: Color(0x17121833), // rgba(18,24,51,.09)
    accentBorder: Color(0x47121833), // rgba(18,24,51,.28)
    accentContrast: Color(0xFFF2E1D7),
    danger: Color(0xFF7D364A),
    areas: {
      Area.ai: AreaColors(bg: Color(0xFF23479E), text: Color(0xFFFFFFFF), dot: Color(0xFF23479E)),
      Area.security: AreaColors(bg: Color(0xFF9C2A6E), text: Color(0xFFFFFFFF), dot: Color(0xFF9C2A6E)),
      Area.software: AreaColors(bg: Color(0xFFE0631E), text: Color(0xFFFFFFFF), dot: Color(0xFFE0631E)),
      Area.mobile: AreaColors(bg: Color(0xFFDB4D88), text: Color(0xFFFFFFFF), dot: Color(0xFFDB4D88)),
      Area.embedded: AreaColors(bg: Color(0xFF8E5B3E), text: Color(0xFFFFFFFF), dot: Color(0xFF8E5B3E)),
      Area.cloud: AreaColors(bg: Color(0xFF2488C2), text: Color(0xFFFFFFFF), dot: Color(0xFF2488C2)),
      Area.data: AreaColors(bg: Color(0xFF248C56), text: Color(0xFFFFFFFF), dot: Color(0xFF248C56)),
      Area.gamedev: AreaColors(bg: Color(0xFF7942BA), text: Color(0xFFFFFFFF), dot: Color(0xFF7942BA)),
      Area.os: AreaColors(bg: Color(0xFF1F8A8A), text: Color(0xFFFFFFFF), dot: Color(0xFF1F8A8A)),
      Area.network: AreaColors(bg: Color(0xFFB07D0E), text: Color(0xFFFFFFFF), dot: Color(0xFFB07D0E)),
      Area.programming: AreaColors(bg: Color(0xFFC0392B), text: Color(0xFFFFFFFF), dot: Color(0xFFC0392B)),
      Area.business: AreaColors(bg: Color(0xFF52667A), text: Color(0xFFFFFFFF), dot: Color(0xFF52667A)),
    },
  );

  static const darkPalette = TpColors(
    dark: true,
    bgApp: Color(0xFF030408),
    bgCard: Color(0xFF070A12),
    bgSubtle: Color(0xFF0D1220),
    border: Color(0xFF161E31),
    textMain: Color(0xFFF2E1D7),
    // Koyu temada karşılığı: yazılar bir-iki ton daha belirgin (eskiden #B8A79E).
    textMuted: Color(0xFFCCBCB3),
    textBody: Color(0xFFEDE2DB),
    accent: Color(0xFF8C766B),
    accentSoft: Color(0x3D8C766B), // rgba(140,118,107,.24)
    accentBorder: Color(0x52F2E1D7), // rgba(242,225,215,.32)
    accentContrast: Color(0xFFFFFFFF),
    danger: Color(0xFF8F3E55),
    areas: {
      Area.ai: AreaColors(bg: Color(0xFF1E3A7A), text: Color(0xFFF2E1D7), dot: Color(0xFF5D87E6)),
      Area.security: AreaColors(bg: Color(0xFF7A295A), text: Color(0xFFFCEEF6), dot: Color(0xFFC95B9B)),
      Area.software: AreaColors(bg: Color(0xFFC75B24), text: Color(0xFFFFF7F2), dot: Color(0xFFF28B54)),
      Area.mobile: AreaColors(bg: Color(0xFFC4527F), text: Color(0xFFFFF5F9), dot: Color(0xFFF285B0)),
      Area.embedded: AreaColors(bg: Color(0xFF855B44), text: Color(0xFFF2E1D7), dot: Color(0xFFC49378)),
      Area.cloud: AreaColors(bg: Color(0xFF3582B0), text: Color(0xFFF2F9FF), dot: Color(0xFF6BB8E6)),
      Area.data: AreaColors(bg: Color(0xFF327A55), text: Color(0xFFF2FFF8), dot: Color(0xFF66C795)),
      Area.gamedev: AreaColors(bg: Color(0xFF6A429C), text: Color(0xFFF7F2FF), dot: Color(0xFFA97EE0)),
      Area.os: AreaColors(bg: Color(0xFF1F7373), text: Color(0xFFF0FFFF), dot: Color(0xFF5CC7C7)),
      Area.network: AreaColors(bg: Color(0xFF94690C), text: Color(0xFFFFF8E6), dot: Color(0xFFE0B84A)),
      Area.programming: AreaColors(bg: Color(0xFFA33A30), text: Color(0xFFFFF3F1), dot: Color(0xFFEE7A6E)),
      Area.business: AreaColors(bg: Color(0xFF4A5B6D), text: Color(0xFFF1F5F9), dot: Color(0xFF93A8BF)),
    },
  );
}

@immutable
class AreaColors {
  const AreaColors({required this.bg, required this.text, required this.dot});

  /// Etiketin zemini.
  final Color bg;

  /// Etiketin yazısı.
  final Color text;

  /// Alan kartının çerçevesi ve simgesi.
  final Color dot;
}

/// Yazı boyutu tercihi: prototipte kök yazı boyutunu (rem) değiştirir; rem ile ölçülen her şey (yazılar,
/// boşluklar, köşeler, görsel yükseklikleri) birlikte büyür ya da küçülür, piksel ile verilenler sabit kalır.
enum FontScale {
  small('Küçük', 14.5),
  normal('Normal', 16),
  large('Büyük', 17.5);

  const FontScale(this.label, this.root);

  final String label;

  /// 1 rem (piksel).
  final double root;

  static FontScale fromName(String? name) => FontScale.values.firstWhere((f) => f.name == name, orElse: () => normal);
}

const String kSans = 'Inter';
const String kMono = 'JetBrainsMono';
const String kSerif = 'Newsreader';

/// Ekranlara verilen tasarım ölçüleri: renkler ve 1 rem'in piksel karşılığı.
class Tp extends InheritedWidget {
  const Tp({super.key, required this.c, required this.root, required super.child});

  final TpColors c;
  final double root;

  static Tp of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<Tp>()!;

  double rem(double value) => value * root;

  /// Yazı stili. [size] piksel olarak verilir (rem ölçüleri için `t.rem(0.75)` kullanılır).
  TextStyle text(
    double size, {
    FontWeight weight = FontWeight.w400,
    Color? color,
    double height = 1.5,
    String family = kSans,
    double tracking = 0,
    bool italic = false,
    TextDecoration? decoration,
  }) {
    return TextStyle(
      fontFamily: family,
      fontFamilyFallback: const [kMono, kSans],
      fontSize: size,
      fontWeight: weight,
      fontStyle: italic ? FontStyle.italic : FontStyle.normal,
      color: color ?? c.textMain,
      height: height,
      letterSpacing: tracking * size,
      leadingDistribution: TextLeadingDistribution.even,
      decoration: decoration,
    );
  }

  TextStyle mono(
    double size, {
    FontWeight weight = FontWeight.w400,
    Color? color,
    double height = 1.5,
    double tracking = 0,
    bool italic = false,
  }) => text(size, weight: weight, color: color, height: height, family: kMono, tracking: tracking, italic: italic);

  TextStyle serif(double size, {FontWeight weight = FontWeight.w700, Color? color, double height = 1.25}) =>
      text(size, weight: weight, color: color, height: height, family: kSerif);

  /// Tailwind `text-xs` (0,75rem; satır yüksekliği 1rem).
  TextStyle get xs => text(rem(0.75), height: 1 / 0.75);

  /// Tailwind `tracking-tight` / `tracking-wider` katsayıları.
  static const double tight = -0.025;
  static const double wider = 0.05;

  @override
  bool updateShouldNotify(Tp oldWidget) => oldWidget.c != c || oldWidget.root != root;
}

extension TpContext on BuildContext {
  Tp get tp => Tp.of(this);
}

ThemeData buildTheme(TpColors c) {
  final base = c.dark ? ThemeData.dark() : ThemeData.light();
  return base.copyWith(
    scaffoldBackgroundColor: c.bgApp,
    canvasColor: c.bgApp,
    colorScheme: base.colorScheme.copyWith(
      brightness: c.dark ? Brightness.dark : Brightness.light,
      primary: c.accent,
      onPrimary: c.accentContrast,
      surface: c.bgCard,
      onSurface: c.textMain,
      error: c.red600,
    ),
    textTheme: base.textTheme.apply(fontFamily: kSans, bodyColor: c.textMain, displayColor: c.textMain),
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    splashColor: Colors.transparent,
    hoverColor: Colors.transparent,
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: c.accent,
      selectionColor: c.accentSoft,
      selectionHandleColor: c.accent,
    ),
    appBarTheme: AppBarTheme(systemOverlayStyle: c.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark),
  );
}

/// Durum çubuğu ve gezinme çubuğu renkleri temaya uyar.
SystemUiOverlayStyle overlayStyle(TpColors c) =>
    (c.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: c.bgApp,
      systemNavigationBarDividerColor: c.border,
      systemNavigationBarIconBrightness: c.dark ? Brightness.light : Brightness.dark,
    );
