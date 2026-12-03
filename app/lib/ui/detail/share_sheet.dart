import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config.dart';
import '../../core/platform_bridge.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/sheet.dart';
import '../widgets/tp_glyphs.dart';
import '../widgets/tp_icon.dart';

/// Paylaşılan metin: uygulamadaki başlık ve haberin bağlantısı. Bağlantı, uygulaması olan kişide haberi doğrudan
/// açar; olmayan kişide haberin özetini ve "Uygulamayı indir" düğmesini gösterir.
String shareText(NewsItem item) => '${item.title}\n${AppConfig.shareLink(item.id)}';

Future<void> showShareSheet(BuildContext context, NewsItem item) =>
    showTpSheet(context, builder: (_) => _ShareBody(item: item));

class _ShareBody extends ConsumerWidget {
  const _ShareBody({required this.item});

  final NewsItem item;

  static const _targets = [
    (ShareTarget.whatsapp, 'WhatsApp', TpGlyphs.messageCircle),
    (ShareTarget.instagram, 'Instagram', TpGlyphs.camera),
    (ShareTarget.sms, 'SMS', TpGlyphs.messageSquare),
    (ShareTarget.telegram, 'Telegram', TpGlyphs.send),
  ];

  Future<void> _send(BuildContext context, WidgetRef ref, ShareTarget target, String name) async {
    final navigator = Navigator.of(context);
    final ok = await PlatformBridge.share(target, shareText(item));
    if (ok) {
      navigator.pop();
    } else {
      ref.read(toastProvider.notifier).show('$name açılamadı. Uygulama yüklü değilse bağlantıyı kopyalayabilirsiniz.');
    }
  }

  Future<void> _copy(BuildContext context, WidgetRef ref) async {
    final navigator = Navigator.of(context);
    await Clipboard.setData(ClipboardData(text: shareText(item)));
    navigator.pop();
    ref.read(toastProvider.notifier).show('Başlık ve haber bağlantısı panoya kopyalandı.');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tp;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetHeader(
          title: 'Haberi Paylaş',
          subtitle: 'Başlık ve haberin bağlantısı gönderilir',
          actions: [SheetAction('Kapat', () => Navigator.of(context).pop())],
        ),
        SizedBox(height: t.rem(0.75)),
        // Gönderilecek metnin önizlemesi
        Container(
          padding: EdgeInsets.all(t.rem(0.75)),
          decoration: BoxDecoration(
            color: t.c.bgSubtle,
            borderRadius: BorderRadius.circular(t.rem(0.75)),
            border: Border.all(color: t.c.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(item.title, style: t.text(t.rem(0.8125), weight: FontWeight.w600, height: 1.4)),
              SizedBox(height: t.rem(0.25)),
              Text(
                AppConfig.shareLink(item.id),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.mono(10.5, color: t.c.accent),
              ),
            ],
          ),
        ),
        SizedBox(height: t.rem(1)),
        Row(
          children: [
            for (var i = 0; i < _targets.length; i++) ...[
              if (i > 0) SizedBox(width: t.rem(0.5)),
              Expanded(
                child: _TargetButton(
                  label: _targets[i].$2,
                  glyph: _targets[i].$3,
                  onTap: () => _send(context, ref, _targets[i].$1, _targets[i].$2),
                ),
              ),
            ],
          ],
        ),
        SizedBox(height: t.rem(0.75)),
        Row(
          children: [
            Expanded(
              child: _WideButton(label: 'Bağlantıyı Kopyala', glyph: TpGlyphs.copy, onTap: () => _copy(context, ref)),
            ),
            SizedBox(width: t.rem(0.5)),
            Expanded(
              child: _WideButton(
                label: 'Diğer Uygulamalar',
                glyph: TpGlyphs.moreHorizontal,
                onTap: () => _send(context, ref, ShareTarget.system, 'Paylaşım penceresi'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _TargetButton extends StatelessWidget {
  const _TargetButton({required this.label, required this.glyph, required this.onTap});

  final String label;
  final TpGlyph glyph;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    return Press(
      onTap: onTap,
      semanticLabel: '$label ile paylaş',
      child: Container(
        padding: EdgeInsets.symmetric(vertical: t.rem(0.75)),
        decoration: BoxDecoration(
          color: t.c.bgCard,
          borderRadius: BorderRadius.circular(t.rem(0.875)),
          border: Border.all(color: t.c.border),
        ),
        child: Column(
          children: [
            Container(
              width: t.rem(2.25),
              height: t.rem(2.25),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: t.c.accentSoft, shape: BoxShape.circle),
              child: TpIcon(glyph, size: t.rem(1.05), color: t.c.accent),
            ),
            SizedBox(height: t.rem(0.375)),
            Text(label, style: t.text(10.5, weight: FontWeight.w600, height: 1.3)),
          ],
        ),
      ),
    );
  }
}

class _WideButton extends StatelessWidget {
  const _WideButton({required this.label, required this.glyph, required this.onTap});

  final String label;
  final TpGlyph glyph;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    return Press(
      onTap: onTap,
      semanticLabel: label,
      child: Container(
        padding: EdgeInsets.symmetric(vertical: t.rem(0.625), horizontal: t.rem(0.5)),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(t.rem(0.75)),
          border: Border.all(color: t.c.border),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TpIcon(glyph, size: 14, color: t.c.textMain),
            SizedBox(width: t.rem(0.375)),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: t.text(11, weight: FontWeight.w600, height: 1.3),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
