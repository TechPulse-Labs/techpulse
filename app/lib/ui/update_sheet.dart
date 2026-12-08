import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/config.dart';
import '../core/links.dart';
import '../core/theme.dart';
import '../core/update_check.dart';
import '../state/providers.dart';
import 'widgets/sheet.dart';

/// "Yeni sürüm var" penceresi: "İndir" son sürüm sayfasını tarayıcıda açar, "Sonra" bu derleme için bir daha sormaz.
Future<void> showUpdateSheet(BuildContext context, int build) =>
    showTpSheet(context, builder: (_) => _UpdateBody(latest: build));

class _UpdateBody extends ConsumerWidget {
  const _UpdateBody({required this.latest});

  final int latest;

  Future<void> _later(BuildContext context, WidgetRef ref) async {
    await UpdateCheck.dismiss(ref.read(sharedPreferencesProvider), latest);
    if (context.mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tp;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetHeader(
          title: 'Yeni sürüm var',
          subtitle: 'Derleme $latest · kurulu olan ${AppConfig.buildNumber}',
          actions: [SheetAction('Sonra', () => _later(context, ref))],
        ),
        SizedBox(height: t.rem(1)),
        Text(
          'TechPulse\'un yeni sürümü yayımlandı. İndirdiğiniz TechPulse.apk dosyasını açıp "Güncelle"ye dokunmanız '
          'yeterli; kaydettiğiniz haberler ve notlar silinmez.',
          style: t.text(t.rem(0.75), color: t.c.textMuted, height: 1.625),
        ),
        SizedBox(height: t.rem(1)),
        PrimaryButton(
          label: 'İndir',
          onTap: () async {
            Navigator.of(context).pop();
            final uri = webUri(UpdateCheck.releasePage);
            var ok = false;
            if (uri != null) {
              try {
                ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
              } catch (_) {}
            }
            if (!ok) ref.read(toastProvider.notifier).show('Sürüm sayfası açılamadı.');
          },
        ),
      ],
    );
  }
}
