import 'package:flutter/material.dart';

import '../../core/glossary.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../widgets/common.dart';
import '../widgets/sheet.dart';
import '../widgets/tp_glyphs.dart';
import '../widgets/tp_icon.dart';

/// Metindeki kavrama dokununca açılan açıklama kartı (arka plana dokununca da kapanır).
Future<void> showTermSheet(BuildContext context, Term term) {
  final t = context.tp;
  return showTpSheet(
    context,
    dismissible: true,
    shadow: true,
    padding: EdgeInsets.fromLTRB(t.rem(1.25), t.rem(1.25), t.rem(1.25), t.rem(1.5)),
    builder: (_) => _TermBody(term: term),
  );
}

class _TermBody extends StatelessWidget {
  const _TermBody({required this.term});

  final Term term;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final gap = SizedBox(height: t.rem(0.875));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Transform.translate(
          offset: Offset(0, -t.rem(0.25)),
          child: Center(
            child: Container(
              width: t.rem(2.5),
              height: t.rem(0.25),
              decoration: BoxDecoration(color: t.c.neutral400a40, borderRadius: BorderRadius.circular(999)),
            ),
          ),
        ),
        SizedBox(height: t.rem(0.875) - t.rem(0.25)),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: t.rem(0.5), vertical: t.rem(0.125)),
                    decoration: BoxDecoration(color: t.c.accentSoft, borderRadius: BorderRadius.circular(t.rem(0.375))),
                    child: MonoLabel(term.tag, color: t.c.accent, weight: FontWeight.w600),
                  ),
                  SizedBox(height: t.rem(0.25)),
                  Text(term.title, style: t.text(t.rem(1), weight: FontWeight.w700, height: 1.375)),
                  // Kavram İngilizce kullanılıyorsa Türkçe karşılığı küçük olarak.
                  if ((term.tr ?? Glossary.trFor(term.title)) case final tr?) ...[
                    SizedBox(height: t.rem(0.125)),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: 'Türkçesi: ',
                            style: t.text(11, color: t.c.textMuted),
                          ),
                          TextSpan(
                            text: tr,
                            style: t.text(11, weight: FontWeight.w600, color: t.c.textBody),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            SizedBox(width: t.rem(0.75)),
            Press(
              onTap: () => Navigator.of(context).pop(),
              semanticLabel: 'Kapat',
              child: Container(
                padding: EdgeInsets.all(t.rem(0.375)),
                decoration: BoxDecoration(
                  color: t.c.bgSubtle,
                  shape: BoxShape.circle,
                  border: Border.all(color: t.c.border),
                ),
                child: TpIcon(TpGlyphs.x, size: t.rem(0.875), color: t.c.textMuted, strokeWidth: 2.2),
              ),
            ),
          ],
        ),
        gap,
        Text(term.desc, style: t.text(t.rem(0.75), height: 1.625)),
        if (term.example.isNotEmpty) ...[
          gap,
          Container(
            padding: EdgeInsets.all(t.rem(0.75)),
            decoration: BoxDecoration(
              color: t.c.bgSubtle,
              borderRadius: BorderRadius.circular(t.rem(1)),
              border: Border.all(color: t.c.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    TpIcon(TpGlyphs.info, size: t.rem(0.875), color: t.c.accent),
                    SizedBox(width: t.rem(0.375)),
                    Text(
                      'Pratikte Ne İşe Yarar?',
                      style: t.text(11, weight: FontWeight.w700, color: t.c.accent),
                    ),
                  ],
                ),
                SizedBox(height: t.rem(0.25)),
                Text(term.example, style: t.text(11, color: t.c.textMuted, height: 1.625)),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
