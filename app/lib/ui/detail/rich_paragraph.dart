import 'package:flutter/material.dart';

import '../../core/glossary.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../widgets/common.dart';
import '../widgets/tp_glyphs.dart';
import '../widgets/tp_icon.dart';

/// Paragraftaki `[[anahtar|metin]]` işaretlerini dokunulabilir kavram etiketlerine çevirir; işaretsiz metinde geçen
/// temel kavramları (sözlükteki AES, TLS, API gibi) zeminsiz, ayrı renkle, kalın ve noktalı alt çizgiyle gösterip dokunulabilir yapar; sonuna satır
/// arası not düğmesini ekler.
class RichParagraph extends StatelessWidget {
  const RichParagraph({
    super.key,
    required this.text,
    required this.style,
    required this.terms,
    required this.onTerm,
    this.trailing,
    this.justify = true,
    this.glossary,
    this.onGlossary,
  });

  final String text;
  final TextStyle style;
  final Map<String, Term> terms;
  final ValueChanged<String> onTerm;
  final Widget? trailing;

  /// Makale düzeninde iki yana yaslı.
  final bool justify;

  /// Temel kavram işaretlemesinin haber boyunca ortak durumu (her kavram yalnızca ilk geçtiği yerde).
  final GlossaryScope? glossary;
  final ValueChanged<GlossaryEntry>? onGlossary;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final spans = <InlineSpan>[];
    // Temel kavramlar zeminsiz, yazıyla ayrışır: renkli, kalın ve noktalı alt çizgili (iki temada da aynı); dokununca
    // açıklaması açılır. Önceden koyu temada yalnızca renk, açık temada renk ve kalınlık vardı; açık temada renk gövde
    // metnine çok yakın kaldığı için dokunulabilir oldukları fark edilmiyordu.
    final basicColor = Color.lerp(t.c.accent, t.c.textMain, 0.35)!;
    final basicStyle = style.copyWith(
      color: basicColor,
      fontWeight: FontWeight.w600,
      decoration: TextDecoration.underline,
      decorationStyle: TextDecorationStyle.dotted,
      decorationColor: basicColor.withValues(alpha: 0.8),
      decorationThickness: 2,
    );
    void plain(String segment) {
      final scope = glossary;
      if (scope == null || onGlossary == null) {
        spans.add(TextSpan(text: segment));
        return;
      }
      for (final (part, entry) in Glossary.split(segment, scope)) {
        if (entry == null) {
          spans.add(TextSpan(text: part));
        } else {
          spans.add(
            WidgetSpan(
              alignment: PlaceholderAlignment.baseline,
              baseline: TextBaseline.alphabetic,
              child: Press(
                onTap: () => onGlossary!(entry),
                semanticLabel: '$part: temel kavram açıklamasını gör',
                pressedOpacity: 0.6,
                child: Text(part, style: basicStyle),
              ),
            ),
          );
        }
      }
    }

    var last = 0;
    for (final m in kTermMark.allMatches(text)) {
      if (m.start > last) plain(text.substring(last, m.start));
      final key = m.group(1)!;
      final label = m.group(2)!;
      if (terms.containsKey(key)) {
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: TermChip(label: label, style: style, onTap: () => onTerm(key)),
          ),
        );
      } else {
        spans.add(TextSpan(text: label));
      }
      last = m.end;
    }
    if (last < text.length) plain(text.substring(last));
    if (trailing != null) {
      spans.add(WidgetSpan(alignment: PlaceholderAlignment.middle, child: trailing!));
    }
    return Text.rich(
      TextSpan(style: style, children: spans),
      textAlign: justify ? TextAlign.justify : TextAlign.start,
    );
  }
}

/// `.tech-term`: kalın, ana renk, yumuşak vurgu zemini; basılıyken vurgu zemini ve kontrast yazı.
class TermChip extends StatelessWidget {
  const TermChip({super.key, required this.label, required this.style, required this.onTap});

  final String label;
  final TextStyle style;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    return Press(
      onTap: onTap,
      semanticLabel: '$label: kavram açıklamasını gör',
      builder: (context, pressed, _) => Container(
        padding: EdgeInsets.symmetric(horizontal: t.rem(0.32), vertical: t.rem(0.05)),
        decoration: BoxDecoration(
          color: pressed ? t.c.accent : t.c.accentSoft,
          borderRadius: BorderRadius.circular(t.rem(0.375)),
        ),
        child: Text(
          label,
          style: style.copyWith(
            fontWeight: FontWeight.w600,
            color: pressed ? t.c.accentContrast : t.c.textMain,
            height: 1.375,
          ),
        ),
      ),
      child: const SizedBox.shrink(),
    );
  }
}

/// Paragraf sonundaki satır arası not düğmesi: not yoksa "+", varsa sayı.
class CommentTrigger extends StatelessWidget {
  const CommentTrigger({super.key, required this.hasComment, required this.onTap});

  final bool hasComment;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    return Padding(
      padding: EdgeInsets.only(left: t.rem(0.375)),
      child: Press(
        onTap: onTap,
        semanticLabel: 'Satır arası not',
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: t.rem(0.375), vertical: t.rem(0.125)),
          decoration: BoxDecoration(
            color: hasComment ? t.c.accentSoft : t.c.bgSubtle,
            borderRadius: BorderRadius.circular(t.rem(0.375)),
            border: Border.all(color: hasComment ? t.c.accent : t.c.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TpIcon(TpGlyphs.message, size: 10, color: t.c.accent, strokeWidth: 2.2),
              SizedBox(width: t.rem(0.25)),
              Text(
                hasComment ? '1' : '+',
                style: t.mono(
                  10,
                  color: t.c.accent,
                  weight: hasComment ? FontWeight.w700 : FontWeight.w400,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Paragrafın altındaki not kutusu (sol kenarda vurgu çizgisi).
class CommentBox extends StatelessWidget {
  const CommentBox({super.key, required this.text, required this.onTap});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    return Press(
      onTap: onTap,
      pressedOpacity: 0.85,
      child: ClipRRect(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(t.rem(0.5))),
        child: Container(
          padding: EdgeInsets.fromLTRB(t.rem(0.75), t.rem(0.375), t.rem(0.625), t.rem(0.375)),
          decoration: BoxDecoration(
            color: t.c.accentSoft.withValues(alpha: t.c.accentSoft.a * 0.7),
            border: Border(left: BorderSide(color: t.c.accent, width: 2)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(text, style: t.text(11, color: t.c.textMuted, height: 1.375)),
              ),
              SizedBox(width: t.rem(0.5)),
              Text('Düzenle', style: t.mono(9.5, color: t.c.accent)),
            ],
          ),
        ),
      ),
    );
  }
}
