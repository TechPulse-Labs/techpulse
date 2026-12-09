import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/cve.dart';
import '../../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/sheet.dart';
import 'hub_panels.dart';

/// Siber Güvenlik > "CVE ve Exploit" sekmesindeki güvenlik açığı bülteni: son günlerde yayımlanan açıklar, kullanıcının
/// seçtiği CVSS eşiğine göre (9.0+ / 7.0+ / 4.0+, varsayılan 7.0+). Bir açığa dokununca bülten sayfası açılır:
/// giriş paragrafı, Açık Bilgileri, Önerilen Önlemler ve Teknik Ayrıntılar.
/// Bültenin gösterildiği alt başlık.
const cveSubtopic = 'CVE ve Exploit';

class CveBulletinPanel extends ConsumerStatefulWidget {
  const CveBulletinPanel({super.key});

  /// İlk gösterilen ve "Daha fazla göster" ile eklenen açık sayısı.
  static const pageSize = 15;

  @override
  ConsumerState<CveBulletinPanel> createState() => _CveBulletinPanelState();
}

class _CveBulletinPanelState extends ConsumerState<CveBulletinPanel> {
  int _shown = CveBulletinPanel.pageSize;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final min = ref.watch(cvssMinProvider);
    final snapshot = ref.watch(cvesProvider);
    final muted = t.text(t.rem(0.75), color: t.c.textMuted, height: 1.6);

    Widget body;
    final data = snapshot.value?.data;
    if (data == null) {
      body = Padding(
        padding: EdgeInsets.symmetric(vertical: t.rem(1)),
        child: Text(
          snapshot.hasError ? 'Bülten şu anda yüklenemedi. Aşağı çekerek yenileyebilirsiniz.' : 'Bülten yükleniyor…',
          textAlign: TextAlign.center,
          style: muted,
        ),
      );
    } else {
      final items = cveBulletinList(data, min);
      if (items.isEmpty) {
        body = Padding(
          padding: EdgeInsets.symmetric(vertical: t.rem(1)),
          child: Text(
            'Son günlerde CVSS $min.0 ve üstü yeni açık yayımlanmadı. Eşiği düşürerek diğer açıkları görebilirsiniz.',
            textAlign: TextAlign.center,
            style: muted,
          ),
        );
      } else {
        final visible = items.take(_shown).toList();
        body = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: t.rem(0.5)),
            // 7.0 ve üstü son 3 günden, orta seviye (4.0-6.9) yalnızca son 2 günden gelir.
            Text(
              '${min < 7 ? 'Son 2-3 günde' : 'Son 3 günde'} CVSS $min.0 ve üstü ${items.length} açık · aktif istismar edilenler üstte',
              style: t.mono(10, color: t.c.textMuted),
            ),
            for (final c in visible) ...[SizedBox(height: t.rem(0.625)), CveCard(cve: c)],
            if (items.length > visible.length) ...[
              SizedBox(height: t.rem(0.75)),
              Center(
                child: ChoiceButton(
                  label: 'Daha fazla göster (${items.length - visible.length})',
                  selected: false,
                  onTap: () => setState(() => _shown += CveBulletinPanel.pageSize),
                ),
              ),
            ],
          ],
        );
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PanelTitle(
          title: 'Güvenlik Açığı Bülteni',
          caption:
              'NVD’de son günlerde yayımlanan açıklar. Hangi seviyeden haberdar olmak istediğinizi seçin; '
              'dokununca açığın bülteni açılır.',
        ),
        SizedBox(height: t.rem(0.625)),
        Wrap(
          spacing: t.rem(0.375),
          runSpacing: t.rem(0.375),
          children: [
            for (final option in CvssMinController.options)
              ChoiceButton(
                label: switch (option) {
                  9 => '9.0+ Kritik',
                  7 => '7.0+ Yüksek',
                  _ => '$option.0+ Orta',
                },
                selected: min == option,
                onTap: () {
                  ref.read(cvssMinProvider.notifier).set(option);
                  setState(() => _shown = CveBulletinPanel.pageSize);
                },
              ),
          ],
        ),
        body,
      ],
    );
  }
}

/// Seviyenin rengi: kritik ve yüksek kırmızı tonlar, orta turuncu, düşük gri.
Color severityColor(Tp t, CvssSeverity severity) => switch (severity) {
  CvssSeverity.critical => t.c.danger,
  CvssSeverity.high => Color.lerp(t.c.danger, const Color(0xFFE8711A), 0.45)!,
  CvssSeverity.medium => const Color(0xFFB7791F),
  CvssSeverity.low => t.c.textMuted,
};

class _Pill extends StatelessWidget {
  const _Pill(this.label, {this.color});

  final String label;

  /// Dolgu rengi; verilmezse çerçeveli.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: t.rem(0.375), vertical: t.rem(0.125)),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(t.rem(0.375)),
        border: color == null ? Border.all(color: t.c.border) : null,
      ),
      child: Text(
        label,
        style: t.mono(9.5, weight: FontWeight.w700, color: color == null ? t.c.textMain : Colors.white),
      ),
    );
  }
}

class CveCard extends StatelessWidget {
  const CveCard({super.key, required this.cve});

  final CveInfo cve;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final c = cve;
    return Press(
      onTap: () => showCveBulletin(context, c),
      semanticLabel: '${c.id}, ${c.name}, CVSS ${c.score.toStringAsFixed(1)} ${c.severity.label}',
      child: Container(
        padding: EdgeInsets.all(t.rem(0.875)),
        decoration: BoxDecoration(
          color: t.c.bgCard,
          borderRadius: BorderRadius.circular(t.rem(0.75)),
          border: Border.all(color: t.c.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Wrap(
                    spacing: t.rem(0.375),
                    runSpacing: t.rem(0.25),
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(c.id, style: t.mono(11, weight: FontWeight.w700)),
                      _Pill(
                        'CVSS ${c.score.toStringAsFixed(1)} · ${c.severity.label}',
                        color: severityColor(t, c.severity),
                      ),
                      if (c.kev) _Pill('Aktif istismar', color: t.c.danger),
                    ],
                  ),
                ),
                SizedBox(width: t.rem(0.375)),
                Text(Fmt.ago(c.publishedAt), style: t.mono(10, color: t.c.textMuted)),
              ],
            ),
            SizedBox(height: t.rem(0.375)),
            Text(c.name, style: t.text(t.rem(0.8125), weight: FontWeight.w700, height: 1.35)),
            SizedBox(height: t.rem(0.25)),
            Text(c.technology, style: t.mono(10, color: t.c.textMuted)),
            SizedBox(height: t.rem(0.375)),
            Text(
              c.intro,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: t.text(t.rem(0.75), color: t.c.textBody, height: 1.6),
            ),
          ],
        ),
      ),
    );
  }
}

/// Açığın bülten sayfası (alttan açılan pencere).
Future<void> showCveBulletin(BuildContext context, CveInfo cve) =>
    showTpSheet(context, builder: (_) => CveBulletinSheet(cve: cve));

class CveBulletinSheet extends ConsumerWidget {
  const CveBulletinSheet({super.key, required this.cve});

  final CveInfo cve;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tp;
    final c = cve;
    final body = t.text(t.rem(0.8125), color: t.c.textBody, height: 1.65);
    final gap = SizedBox(height: t.rem(1.25));

    Widget heading(String text) => Padding(
      padding: EdgeInsets.only(bottom: t.rem(0.5)),
      child: Text(text, style: t.text(t.rem(0.875), weight: FontWeight.w700, height: 1.4)),
    );

    Widget field(String label, String value, {Color? color}) => Padding(
      padding: EdgeInsets.only(bottom: t.rem(0.375)),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$label: ',
              style: t.text(t.rem(0.8125), weight: FontWeight.w700, height: 1.6),
            ),
            TextSpan(
              text: value,
              style: t.text(t.rem(0.8125), color: color ?? t.c.textBody, height: 1.6),
            ),
          ],
        ),
      ),
    );

    final technical = <(String, String)>[
      if (c.attackPath != null) ('Saldırı yolu', c.attackPath!),
      if (c.weakness != null) ('Zayıflık türü', c.weakness!),
      if (c.vector != null) ('CVSS vektörü', c.vector!),
      if (c.kevDueDate != null)
        ('CISA son tarihi', '${Fmt.longDate(c.kevDueDate!)} (ABD kamu kurumlarının açığı kapatması gereken tarih)'),
      ('Yayımlanma', Fmt.longDate(c.publishedAt)),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetHeader(
          title: c.headline,
          subtitle: c.id,
          actions: [SheetAction('Kapat', () => Navigator.of(context).maybePop())],
        ),
        SizedBox(height: t.rem(1)),
        Wrap(
          spacing: t.rem(0.375),
          runSpacing: t.rem(0.25),
          children: [
            _Pill('CVSS ${c.score.toStringAsFixed(1)} · ${c.severity.label}', color: severityColor(t, c.severity)),
            if (c.kev) _Pill('Aktif istismar (CISA KEV)', color: t.c.danger),
            if (c.ransomware) _Pill('Fidye yazılımında kullanılıyor', color: t.c.danger),
          ],
        ),
        SizedBox(height: t.rem(0.625)),
        Text(c.name, style: t.text(t.rem(1.0625), weight: FontWeight.w700, height: 1.35)),
        SizedBox(height: t.rem(0.625)),
        Text(c.intro, style: body),
        gap,
        heading('Açık Bilgileri'),
        field('CVE Kodu', c.id),
        field('Açık Adı', c.name),
        field('Risk Seviyesi', c.riskLabel, color: severityColor(t, c.severity)),
        field('Etkilenen Teknolojiler', c.technology),
        if (c.versions.isNotEmpty) field('Etkilenen Sürümler', c.versions.join('; ')),
        field('Güvenlik Yaması', c.patchLabel),
        if (c.kev) field('Aktif İstismar', c.ransomware ? 'Evet; fidye yazılımı saldırılarında kullanılıyor' : 'Evet (CISA KEV)'),
        if (c.actions.isNotEmpty) ...[
          gap,
          heading('Önerilen Önlemler'),
          for (final a in c.actions)
            Padding(
              padding: EdgeInsets.only(bottom: t.rem(0.375)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('•  ', style: body.copyWith(color: t.c.accent, fontWeight: FontWeight.w700)),
                  Expanded(child: Text(a, style: body)),
                ],
              ),
            ),
        ],
        gap,
        heading('Teknik Ayrıntılar'),
        for (final (label, value) in technical) field(label, value),
        if (c.descriptionTr != null) ...[
          SizedBox(height: t.rem(0.375)),
          Text('Kayıttaki açıklama', style: t.mono(10, color: t.c.textMuted)),
          SizedBox(height: t.rem(0.25)),
          Text(c.descriptionTr!, style: body),
        ] else if (c.description.isNotEmpty) ...[
          SizedBox(height: t.rem(0.375)),
          Text('Kayıttaki özgün açıklama (İngilizce)', style: t.mono(10, color: t.c.textMuted)),
          SizedBox(height: t.rem(0.25)),
          Text(c.description, style: t.text(t.rem(0.75), color: t.c.textMuted, height: 1.6)),
        ],
        gap,
        LinkRow(label: 'NVD kaydını aç', url: c.url),
        if (c.advisoryUrl != null) ...[
          SizedBox(height: t.rem(0.75)),
          LinkRow(label: 'Üreticinin güvenlik duyurusunu aç', url: c.advisoryUrl!),
        ],
        SizedBox(height: t.rem(0.5)),
      ],
    );
  }
}
