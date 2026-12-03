import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'tp_glyphs.dart';

/// Prototipteki çizgi simgeleri: boyut, çizgi kalınlığı ve renk birebir verilir.
class TpIcon extends StatelessWidget {
  const TpIcon(this.glyph, {super.key, required this.size, this.color, this.strokeWidth = 2, this.filled = false});

  final TpGlyph glyph;
  final double size;
  final Color? color;
  final double strokeWidth;

  /// İçi dolu (ör. kaydedilmiş haberin yer imi).
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final round = glyph.round ? ' stroke-linecap="round" stroke-linejoin="round"' : '';
    final svg =
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="${filled ? 'currentColor' : 'none'}" '
        'stroke="currentColor" stroke-width="$strokeWidth"$round>${glyph.body}</svg>';
    return SizedBox(
      width: size,
      height: size,
      child: SvgPicture.string(
        svg,
        width: size,
        height: size,
        theme: SvgTheme(currentColor: color ?? DefaultTextStyle.of(context).style.color ?? Colors.black),
      ),
    );
  }
}
