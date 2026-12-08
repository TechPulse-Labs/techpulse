import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/links.dart';
import '../../core/theme.dart';
import '../../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/tp_glyphs.dart';
import '../widgets/tp_icon.dart';

// Alan sayfasındaki bölümlerin ortak parçaları: bölüm başlığı ve dış bağlantı satırı (OWASP Top 10 sekmesinde).

Future<void> openExternal(WidgetRef ref, String url) async {
  final uri = webUri(url);
  if (uri == null) {
    ref.read(toastProvider.notifier).show('Bağlantı açılamadı.');
    return;
  }
  try {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok) ref.read(toastProvider.notifier).show('Bağlantı açılamadı.');
  } catch (_) {
    ref.read(toastProvider.notifier).show('Bağlantı açılamadı.');
  }
}

/// Bölüm başlığı ve açıklaması.
class PanelTitle extends StatelessWidget {
  const PanelTitle({super.key, required this.title, this.caption});

  final String title;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 3,
              height: t.rem(0.875),
              decoration: BoxDecoration(color: t.c.accent, borderRadius: BorderRadius.circular(2)),
            ),
            SizedBox(width: t.rem(0.5)),
            Expanded(
              child: Text(title, style: t.text(t.rem(0.9375), weight: FontWeight.w700, height: 1.3)),
            ),
          ],
        ),
        if (caption != null) ...[
          SizedBox(height: t.rem(0.25)),
          Text(caption!, style: t.text(t.rem(0.7), color: t.c.textMuted, height: 1.5)),
        ],
      ],
    );
  }
}

/// "… sayfasını aç ↗" satırı.
class LinkRow extends ConsumerWidget {
  const LinkRow({super.key, required this.label, required this.url});

  final String label;
  final String url;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tp;
    return Press(
      onTap: () => openExternal(ref, url),
      semanticLabel: label,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: t.mono(11, color: t.c.accent, weight: FontWeight.w600),
            ),
          ),
          SizedBox(width: t.rem(0.25)),
          TpIcon(TpGlyphs.externalLink, size: 12, color: t.c.accent),
        ],
      ),
    );
  }
}
