import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../core/areas.dart';
import '../../core/config.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import 'tp_glyphs.dart';
import 'tp_icon.dart';

/// Dokunulabilir alan: basılıyken hafifçe saydamlaşır (prototipteki `hover:opacity-90` / `active:opacity-75`).
class Press extends StatefulWidget {
  const Press({
    super.key,
    required this.child,
    this.onTap,
    this.pressedOpacity = 0.75,
    this.semanticLabel,
    this.builder,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double pressedOpacity;
  final String? semanticLabel;

  /// Basılı durumda farklı görünüm gerekiyorsa (ör. kavram işareti).
  final Widget Function(BuildContext context, bool pressed, Widget child)? builder;

  @override
  State<Press> createState() => _PressState();
}

class _PressState extends State<Press> {
  bool _pressed = false;

  void _set(bool value) {
    if (_pressed != value && mounted) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final content = widget.builder != null
        ? widget.builder!(context, _pressed, widget.child)
        : AnimatedOpacity(
            opacity: _pressed ? widget.pressedOpacity : 1,
            duration: const Duration(milliseconds: 90),
            child: widget.child,
          );
    return Semantics(
      button: enabled,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapDown: enabled ? (_) => _set(true) : null,
        onTapUp: enabled ? (_) => _set(false) : null,
        onTapCancel: enabled ? () => _set(false) : null,
        child: content,
      ),
    );
  }
}

/// Alan etiketi. Prototipte kullanıldığı yere göre boyutu değişir.
enum BadgeStyle {
  /// Haber kartının görseli üzerinde: büyük harf, `px-2.5 py-1 rounded-md text-[10px] tracking-wider shadow-sm`.
  card,

  /// Popüler listesi: `px-2 py-0.5 rounded text-[9.5px]`.
  popular,

  /// Gündemdeki konular: `px-1.5 py-0.5 rounded text-[9px]`.
  trending,

  /// Kaydedilenler, bildirimler ve alan sayfası: `px-1.5 py-0.5 rounded text-[10px]`.
  small,
}

class AreaBadge extends StatelessWidget {
  const AreaBadge(this.area, {super.key, this.style = BadgeStyle.small});

  final Area area;
  final BadgeStyle style;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final colors = t.c.area(area);
    final (double size, EdgeInsets pad, double radius) = switch (style) {
      BadgeStyle.card => (10.0, EdgeInsets.symmetric(horizontal: t.rem(0.625), vertical: t.rem(0.25)), t.rem(0.375)),
      BadgeStyle.popular => (9.5, EdgeInsets.symmetric(horizontal: t.rem(0.5), vertical: t.rem(0.125)), t.rem(0.25)),
      BadgeStyle.trending => (9.0, EdgeInsets.symmetric(horizontal: t.rem(0.375), vertical: t.rem(0.125)), t.rem(0.25)),
      BadgeStyle.small => (10.0, EdgeInsets.symmetric(horizontal: t.rem(0.375), vertical: t.rem(0.125)), t.rem(0.25)),
    };
    final upper = style == BadgeStyle.card;
    return Container(
      padding: pad,
      decoration: BoxDecoration(
        color: colors.bg,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: upper ? const [BoxShadow(color: Color(0x0D000000), blurRadius: 2, offset: Offset(0, 1))] : null,
      ),
      child: Text(
        upper ? Fmt.upper(area.label) : area.label,
        style: t.mono(size, weight: FontWeight.w600, color: colors.text, height: 1.5, tracking: upper ? Tp.wider : 0),
      ),
    );
  }
}

/// Seçilebilir düğme (filtre, tema, sıralama): seçiliyken vurgu zemini ve kontrast yazı, değilse çerçeve.
class ChoiceButton extends StatelessWidget {
  const ChoiceButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.padding,
    this.fontSize = 11,
    this.radius,
    this.expand = false,
    this.selectedBorder = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final EdgeInsets? padding;
  final double fontSize;
  final double? radius;

  /// Izgarada hücreyi doldurur ve yazıyı ortalar.
  final bool expand;

  /// Seçiliyken çerçeve de vurgu rengi olur (ilgi alanı çipleri).
  final bool selectedBorder;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final pad = padding ?? EdgeInsets.symmetric(horizontal: t.rem(0.625), vertical: t.rem(0.375));
    final r = radius ?? t.rem(0.5);
    final text = Text(
      label,
      textAlign: TextAlign.center,
      style: t.text(
        fontSize,
        weight: selected ? FontWeight.w600 : FontWeight.w400,
        color: selected ? t.c.accentContrast : t.c.textMain,
        height: 1.5,
      ),
    );
    return Press(
      onTap: onTap,
      pressedOpacity: 0.85,
      child: Container(
        padding: pad,
        alignment: expand ? Alignment.center : null,
        decoration: BoxDecoration(
          color: selected ? t.c.accent : null,
          borderRadius: BorderRadius.circular(r),
          border: selected
              ? (selectedBorder ? Border.all(color: t.c.accent) : Border.all(color: Colors.transparent))
              : Border.all(color: t.c.border),
        ),
        child: text,
      ),
    );
  }
}

/// Yuvarlak köşeli, çerçeveli simge düğmesi (filtre, bildirim); köşede isteğe bağlı nokta.
class IconBoxButton extends StatelessWidget {
  const IconBoxButton({
    super.key,
    required this.glyph,
    required this.onTap,
    required this.iconSize,
    required this.padding,
    required this.radius,
    this.dot = false,
    this.dotInset,
    this.strokeWidth = 1.8,
    this.tooltip,
  });

  final TpGlyph glyph;
  final VoidCallback onTap;
  final double iconSize;
  final double padding;
  final double radius;
  final bool dot;
  final double? dotInset;
  final double strokeWidth;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final inset = dotInset ?? t.rem(0.375);
    return Press(
      onTap: onTap,
      semanticLabel: tooltip,
      child: Container(
        padding: EdgeInsets.all(padding),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: t.c.border),
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            TpIcon(glyph, size: iconSize, color: t.c.textMain, strokeWidth: strokeWidth),
            if (dot)
              Positioned(
                top: inset - padding - 1,
                right: inset - padding - 1,
                child: Container(
                  width: t.rem(0.375),
                  height: t.rem(0.375),
                  decoration: BoxDecoration(color: t.c.accent, shape: BoxShape.circle),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Arama kutusu: solda büyüteç, yazı varken sağda ✕.
/// Yazı kutusundaki "temizle" (×) düğmesi: kutu boş değilken görünür; dokununca yazı silinir ve kutu odaklanır,
/// böylece yeni bir şey yazılabilir.
class ClearTextButton extends StatelessWidget {
  const ClearTextButton({super.key, required this.controller, this.focusNode});

  final TextEditingController controller;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        if (value.text.isEmpty) return const SizedBox.shrink();
        return Press(
          onTap: () {
            controller.clear();
            focusNode?.requestFocus();
          },
          semanticLabel: 'Yazıyı temizle',
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: t.rem(0.5), vertical: t.rem(0.375)),
            child: Container(
              padding: EdgeInsets.all(t.rem(0.25)),
              decoration: BoxDecoration(color: t.c.neutral400a40, shape: BoxShape.circle),
              child: TpIcon(TpGlyphs.x, size: 10, color: t.c.textMain, strokeWidth: 2.6),
            ),
          ),
        );
      },
    );
  }
}

class TpSearchField extends StatefulWidget {
  const TpSearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.iconSize,
    required this.leftPadding,
    this.onChanged,
    this.onSubmitted,
    this.submitAction = TextInputAction.search,
  });

  final TextEditingController controller;
  final String hint;
  final double iconSize;

  /// Yazının soldan boşluğu (`pl-9` veya `pl-8`).
  final double leftPadding;
  final ValueChanged<String>? onChanged;

  /// Klavyedeki onay tuşu (ör. kendi alanını eklemek için "Ekle").
  final ValueChanged<String>? onSubmitted;
  final TextInputAction submitAction;

  @override
  State<TpSearchField> createState() => _TpSearchFieldState();
}

class _TpSearchFieldState extends State<TpSearchField> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
    widget.controller.addListener(_changed);
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final style = t.text(t.rem(0.75), height: 1 / 0.75);
    final hasText = widget.controller.text.trim().isNotEmpty;
    return Container(
      decoration: BoxDecoration(
        color: t.c.bgSubtle,
        borderRadius: BorderRadius.circular(t.rem(0.75)),
        border: Border.all(color: _focus.hasFocus ? t.c.accent : t.c.border),
      ),
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          Padding(
            padding: EdgeInsets.only(left: t.rem(0.75)),
            child: TpIcon(TpGlyphs.search, size: widget.iconSize, color: t.c.textMuted, strokeWidth: 1.8),
          ),
          TextField(
            controller: widget.controller,
            focusNode: _focus,
            onChanged: widget.onChanged,
            onSubmitted: widget.onSubmitted,
            style: style,
            cursorColor: t.c.accent,
            textInputAction: widget.submitAction,
            decoration: InputDecoration(
              isDense: true,
              border: InputBorder.none,
              hintText: widget.hint,
              hintStyle: style.copyWith(color: t.c.textMuted.withValues(alpha: 0.75)),
              contentPadding: EdgeInsets.fromLTRB(widget.leftPadding, t.rem(0.5), t.rem(2), t.rem(0.5)),
            ),
          ),
          if (hasText)
            Positioned(
              right: t.rem(0.625),
              child: Press(
                onTap: () {
                  widget.controller.clear();
                  widget.onChanged?.call('');
                },
                semanticLabel: 'Aramayı temizle',
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: t.rem(0.25), vertical: t.rem(0.25)),
                  child: Text(
                    '✕',
                    style: t.mono(t.rem(0.75), color: t.c.textMuted, height: 1 / 0.75),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Aç/kapa anahtarı (`w-9 h-5 rounded-full p-0.5`).
class TpToggle extends StatelessWidget {
  const TpToggle({super.key, required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    return Semantics(
      toggled: value,
      child: Press(
        onTap: () => onChanged(!value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: t.rem(2.25),
          height: t.rem(1.25),
          padding: EdgeInsets.all(t.rem(0.125)),
          decoration: BoxDecoration(
            color: value ? t.c.accent : t.c.neutral400a40,
            borderRadius: BorderRadius.circular(999),
          ),
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: t.rem(1),
            height: t.rem(1),
            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
          ),
        ),
      ),
    );
  }
}

/// Bölüm etiketi (`text-[10px] font-mono uppercase tracking-wider`).
class MonoLabel extends StatelessWidget {
  const MonoLabel(this.text, {super.key, this.color, this.size = 10, this.weight = FontWeight.w400});

  final String text;
  final Color? color;
  final double size;
  final FontWeight weight;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    return Text(
      Fmt.upper(text),
      style: t.mono(size, color: color ?? t.c.textMuted, weight: weight, tracking: Tp.wider),
    );
  }
}

// ---------------------------------------------------------------------------
// Logo: siyah zeminde nabız çizgisi ve hareli pudra nokta (tools/brand/logo.py ile aynı çizim)
// ---------------------------------------------------------------------------

/// Nabız işaretinin SVG'si (açılış ekranında büyük boyda, siyah zeminde kullanılır).
const String kPulseMarkSvg = _logoMark;

/// İşaret, 36 birimlik kutuda (açılış ekranındaki konum ve boyut).
const _logoMark = '''<svg xmlns="http://www.w3.org/2000/svg" width="54" height="54" viewBox="0 0 36 36" fill="none">
<defs>
<radialGradient id="hg" cx="50%" cy="50%" r="50%">
<stop offset="0" stop-color="#FFCEB4" stop-opacity="0.51"/>
<stop offset="0.27" stop-color="#FFCFB7" stop-opacity="0.459"/>
<stop offset="0.324" stop-color="#FFD8CB" stop-opacity="0.384"/>
<stop offset="0.378" stop-color="#FFDFDB" stop-opacity="0.31"/>
<stop offset="0.432" stop-color="#FFE7F7" stop-opacity="0.247"/>
<stop offset="0.486" stop-color="#ECDEFF" stop-opacity="0.212"/>
<stop offset="0.54" stop-color="#BDBDFF" stop-opacity="0.196"/>
<stop offset="0.595" stop-color="#96A6FF" stop-opacity="0.18"/>
<stop offset="0.649" stop-color="#769BFF" stop-opacity="0.161"/>
<stop offset="0.703" stop-color="#7C99FF" stop-opacity="0.137"/>
<stop offset="0.757" stop-color="#7B95FF" stop-opacity="0.114"/>
<stop offset="0.811" stop-color="#7497FF" stop-opacity="0.086"/>
<stop offset="0.865" stop-color="#809FFF" stop-opacity="0.063"/>
<stop offset="0.919" stop-color="#8BA2FF" stop-opacity="0.043"/>
<stop offset="0.973" stop-color="#6060FF" stop-opacity="0.031"/>
<stop offset="1" stop-color="#2A3552" stop-opacity="0"/></radialGradient>
<radialGradient id="hd" cx="50%" cy="50%" r="50%">
<stop offset="0" stop-color="#F3E2D6" stop-opacity="1"/>
<stop offset="0.8" stop-color="#F1DED0" stop-opacity="1"/>
<stop offset="1" stop-color="#D9BFA9" stop-opacity="1"/></radialGradient></defs>
<circle cx="26.5" cy="23.8" r="9.4" fill="url(#hg)"/>
<circle cx="26.5" cy="23.8" r="2.3" fill="url(#hd)"/>
<path d="M5.5 17H11.5L15.2 8.2L18.2 23.5V31.5" fill="none" stroke="#F8F3F0" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M18.2 24.5L22 17H30.5" fill="none" stroke="#F8F3F0" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"/></svg>''';

/// İşaret, logodaki karo oranında: karonun tamamına çizilince tasarımdaki boyut ve konumda durur.
const _logoTile =
    '''<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="-5.11 -4.01 47.10 47.10" fill="none">
<defs>
<radialGradient id="tg" cx="50%" cy="50%" r="50%">
<stop offset="0" stop-color="#FFCEB4" stop-opacity="0.51"/>
<stop offset="0.27" stop-color="#FFCFB7" stop-opacity="0.459"/>
<stop offset="0.324" stop-color="#FFD8CB" stop-opacity="0.384"/>
<stop offset="0.378" stop-color="#FFDFDB" stop-opacity="0.31"/>
<stop offset="0.432" stop-color="#FFE7F7" stop-opacity="0.247"/>
<stop offset="0.486" stop-color="#ECDEFF" stop-opacity="0.212"/>
<stop offset="0.54" stop-color="#BDBDFF" stop-opacity="0.196"/>
<stop offset="0.595" stop-color="#96A6FF" stop-opacity="0.18"/>
<stop offset="0.649" stop-color="#769BFF" stop-opacity="0.161"/>
<stop offset="0.703" stop-color="#7C99FF" stop-opacity="0.137"/>
<stop offset="0.757" stop-color="#7B95FF" stop-opacity="0.114"/>
<stop offset="0.811" stop-color="#7497FF" stop-opacity="0.086"/>
<stop offset="0.865" stop-color="#809FFF" stop-opacity="0.063"/>
<stop offset="0.919" stop-color="#8BA2FF" stop-opacity="0.043"/>
<stop offset="0.973" stop-color="#6060FF" stop-opacity="0.031"/>
<stop offset="1" stop-color="#2A3552" stop-opacity="0"/></radialGradient>
<radialGradient id="td" cx="50%" cy="50%" r="50%">
<stop offset="0" stop-color="#F3E2D6" stop-opacity="1"/>
<stop offset="0.8" stop-color="#F1DED0" stop-opacity="1"/>
<stop offset="1" stop-color="#D9BFA9" stop-opacity="1"/></radialGradient></defs>
<circle cx="26.5" cy="23.8" r="9.4" fill="url(#tg)"/>
<circle cx="26.5" cy="23.8" r="2.3" fill="url(#td)"/>
<path d="M5.5 17H11.5L15.2 8.2L18.2 23.5V31.5" fill="none" stroke="#F8F3F0" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M18.2 24.5L22 17H30.5" fill="none" stroke="#F8F3F0" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"/></svg>''';

/// Logo karosu: siyah zemin, ince çerçeve ve nabız işareti. [hero]: tanıtım ekranı (80 px), değilse üst çubuk (32 px).
class PulseMark extends StatelessWidget {
  const PulseMark({super.key, this.hero = false});

  final bool hero;

  /// Karonun köşe yarıçapı (kenarın %22'si) ve çerçeve rengi logodaki gibidir.
  static const Color background = Color(0xFF000000);
  static const Color ring = Color(0xFF2B2D39);

  @override
  Widget build(BuildContext context) {
    final box = hero ? 80.0 : 32.0;
    return Container(
      width: box,
      height: box,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(box * 0.22),
        color: background,
        border: Border.all(color: ring, width: hero ? 1.5 : 1),
        boxShadow: hero
            ? const [BoxShadow(color: Color(0xA6030408), blurRadius: 30, offset: Offset(0, 12))]
            : const [BoxShadow(color: Color(0x0D000000), blurRadius: 2, offset: Offset(0, 1))],
      ),
      alignment: Alignment.center,
      child: SvgPicture.string(_logoTile, width: box, height: box),
    );
  }
}

/// "TechPulse" yazısı; "Pulse" pudra tonunda.
class Wordmark extends StatelessWidget {
  const Wordmark({super.key, required this.size, this.techColor});

  final double size;
  final Color? techColor;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final style = t.text(size, weight: FontWeight.w700, height: 1, tracking: Tp.tight);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: 'Tech',
            style: style.copyWith(color: techColor ?? t.c.textMain),
          ),
          TextSpan(
            text: 'Pulse',
            style: style.copyWith(color: t.c.pulse),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Haber görseli
// ---------------------------------------------------------------------------

/// Haber görseli: haberin kendi görseli; görsel yoksa ya da açılamazsa alanın kapak görseli (assets/covers).
/// Yüklenirken koyu zemin görünür.
class NewsImage extends StatelessWidget {
  const NewsImage({super.key, required this.url, required this.area});

  final String? url;
  final Area? area;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final fallback = AreaCover(area: area);
    final u = url;
    if (u == null) return fallback;
    final override = AppConfig.imageOverride?.call(u);
    if (override != null) return Image(image: override, fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback);
    if (!AppConfig.networkImages) return fallback;
    return CachedNetworkImage(
      imageUrl: u,
      fit: BoxFit.cover,
      fadeInDuration: const Duration(milliseconds: 180),
      placeholder: (_, _) => Container(color: t.c.neutral900),
      errorWidget: (_, _, _) => fallback,
    );
  }
}

/// Alanın kapak görseli: görseli olmayan haberlerde gösterilir. Alan bilinmiyorsa ya da kapak okunamazsa alanın
/// simgesiyle koyu zemin çizilir.
class AreaCover extends StatelessWidget {
  const AreaCover({super.key, required this.area});

  final Area? area;

  static String asset(Area area) => 'assets/covers/${area.name}.webp';

  @override
  Widget build(BuildContext context) {
    final a = area;
    if (a == null) return _Placeholder(area: a);
    return Image.asset(
      asset(a),
      fit: BoxFit.cover,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => _Placeholder(area: a),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.area});

  final Area? area;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final area = this.area;
    final colors = area != null ? t.c.area(area) : null;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [colors?.bg ?? t.c.neutral900, t.c.neutral900],
        ),
      ),
      alignment: Alignment.center,
      child: area == null
          ? null
          : TpIcon(areaGlyph(area), size: 36, color: Colors.white.withValues(alpha: 0.55), strokeWidth: 1.5),
    );
  }
}

TpGlyph areaGlyph(Area area) => switch (area) {
  Area.software => TpGlyphs.codeXml,
  Area.mobile => TpGlyphs.smartphone,
  Area.ai => TpGlyphs.brainCircuit,
  Area.data => TpGlyphs.chartData,
  Area.security => TpGlyphs.shieldCheck,
  Area.cloud => TpGlyphs.cloudCog,
  Area.gamedev => TpGlyphs.gamepad,
  Area.embedded => TpGlyphs.cpu,
  Area.os => TpGlyphs.monitor,
  Area.network => TpGlyphs.network,
};

/// Ekranların altındaki boşluk (`pb-24`): alt menünün arkasında kalmasın.
class BottomSpacer extends StatelessWidget {
  const BottomSpacer({super.key});

  @override
  Widget build(BuildContext context) => SizedBox(height: context.tp.rem(6) + MediaQuery.paddingOf(context).bottom);
}
