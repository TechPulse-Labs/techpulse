import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/areas.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/hub_models.dart';
import '../../data/repository.dart';
import '../../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/tp_glyphs.dart';
import '../widgets/tp_icon.dart';

/// Alan sayfası sekmelerindeki veri bölümleri: öne çıkan modeller, günün makaleleri, güvenlik açıkları (CVSS eşiği
/// seçilebilir), CISA KEV, son sürümler, veri setleri, kesintiler ve popüler oyunlar. Her kayıt dokununca kaynağında
/// açılır.

Future<void> openExternal(WidgetRef ref, String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null || !uri.hasScheme) return;
  try {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok) ref.read(toastProvider.notifier).show('Bağlantı açılamadı.');
  } catch (_) {
    ref.read(toastProvider.notifier).show('Bağlantı açılamadı.');
  }
}

/// 1.234 → "1,2 B", 3.400.000 → "3,4 Mn".
String compactCount(int n) {
  String one(double v) => v.toStringAsFixed(v >= 10 ? 0 : 1).replaceAll('.', ',').replaceAll(',0', '');
  if (n >= 1000000) return '${one(n / 1000000)} Mn';
  if (n >= 1000) return '${one(n / 1000)} B';
  return '$n';
}

/// 7.000.000.000 → "7 milyar parametre".
String paramCount(int n) {
  String one(double v) => v.toStringAsFixed(v >= 10 ? 0 : 1).replaceAll('.', ',').replaceAll(',0', '');
  if (n >= 1000000000000) return '${one(n / 1000000000000)} trilyon parametre';
  if (n >= 1000000000) return '${one(n / 1000000000)} milyar parametre';
  return '${one(n / 1000000)} milyon parametre';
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

class _Card extends StatelessWidget {
  const _Card({required this.child, required this.onTap, this.label});

  final Widget child;
  final VoidCallback onTap;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    return Press(
      onTap: onTap,
      pressedOpacity: 0.9,
      semanticLabel: label,
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(t.rem(0.875)),
        decoration: BoxDecoration(
          color: t.c.bgCard,
          borderRadius: BorderRadius.circular(t.rem(1)),
          border: Border.all(color: t.c.border),
        ),
        child: child,
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.text, {this.color, this.textColor, this.border = false});

  final String text;
  final Color? color;
  final Color? textColor;
  final bool border;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: t.rem(0.375), vertical: t.rem(0.0625)),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(t.rem(0.3)),
        border: border ? Border.all(color: t.c.border) : null,
      ),
      child: Text(
        text,
        style: t.mono(9.5, weight: FontWeight.w700, color: textColor ?? t.c.textMain, height: 1.5),
      ),
    );
  }
}

/// Kayıtları önce [initial] tane, "Tümünü göster" ile hepsini gösterir.
class _Expandable<T> extends StatefulWidget {
  const _Expandable({super.key, required this.items, required this.builder, this.initial = 5});

  final List<T> items;
  final Widget Function(T item) builder;
  final int initial;

  @override
  State<_Expandable<T>> createState() => _ExpandableState<T>();
}

class _ExpandableState<T> extends State<_Expandable<T>> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final shown = _all ? widget.items : widget.items.take(widget.initial).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final item in shown) ...[SizedBox(height: t.rem(0.625)), widget.builder(item)],
        if (widget.items.length > widget.initial) ...[
          SizedBox(height: t.rem(0.625)),
          Press(
            onTap: () => setState(() => _all = !_all),
            child: Container(
              padding: EdgeInsets.symmetric(vertical: t.rem(0.5)),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(t.rem(0.75)),
                border: Border.all(color: t.c.border),
              ),
              child: Text(
                _all ? 'Daha az göster' : 'Tümünü göster (${widget.items.length})',
                style: t.mono(11, weight: FontWeight.w600, color: t.c.accent),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Yükleniyor / hata / boş durumları ortak biçimde gösterir.
Widget _state<T>(
  BuildContext context,
  AsyncValue<Snapshot<List<T>>> value,
  Widget Function(List<T> items) builder, {
  required String empty,
}) {
  final t = context.tp;
  Widget message(String text) => Padding(
    padding: EdgeInsets.symmetric(vertical: t.rem(1)),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: t.text(t.rem(0.75), color: t.c.textMuted, height: 1.6),
    ),
  );
  final data = value.value?.data;
  if (data == null) {
    return message(
      value.hasError ? 'Veriler şu an alınamadı. İnternet bağlantınızı kontrol edin.' : 'Veriler yükleniyor...',
    );
  }
  if (data.isEmpty) return message(empty);
  return builder(data);
}

// ---------------------------------------------------------------------------
// Yapay zekâ
// ---------------------------------------------------------------------------

class ModelsPanel extends ConsumerWidget {
  const ModelsPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tp;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PanelTitle(
          title: 'Öne Çıkan Modeller',
          caption: 'Hugging Face’te son günlerde en çok ilgi gören modeller; dokununca model sayfası açılır.',
        ),
        _state<ModelInfo>(
          context,
          ref.watch(modelsProvider),
          (items) => _Expandable<ModelInfo>(
            items: items,
            builder: (m) => _Card(
              label: m.name,
              onTap: () => openExternal(ref, m.url),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      _Pill('#${m.rank}', color: t.c.area(Area.ai).bg, textColor: t.c.area(Area.ai).text),
                      SizedBox(width: t.rem(0.5)),
                      Expanded(
                        child: Text(
                          m.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.text(t.rem(0.875), weight: FontWeight.w700, height: 1.3),
                        ),
                      ),
                      Text('${compactCount(m.likes)} beğeni', style: t.mono(10, color: t.c.textMuted)),
                    ],
                  ),
                  SizedBox(height: t.rem(0.25)),
                  Text(
                    [
                      m.author,
                      if (m.task.isNotEmpty) m.task,
                      if (m.parameters != null) paramCount(m.parameters!),
                    ].join(' · '),
                    style: t.mono(10, color: t.c.textMuted),
                  ),
                  if (m.summary != null) ...[
                    SizedBox(height: t.rem(0.375)),
                    Text(m.summary!, style: t.text(t.rem(0.75), color: t.c.textBody, height: 1.6)),
                  ],
                ],
              ),
            ),
          ),
          empty: 'Şu an listelenecek model yok.',
        ),
      ],
    );
  }
}

class PapersPanel extends ConsumerWidget {
  const PapersPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tp;
    final now = ref.watch(clockProvider)();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PanelTitle(
          title: 'Günün Makaleleri',
          caption: 'Hugging Face Daily Papers’ta son günlerde en çok oy alan araştırmalar; dokununca makale açılır.',
        ),
        _state<PaperInfo>(context, ref.watch(papersProvider), (items) {
          final recent = items.where((p) => now.difference(p.publishedAt).inDays < 5).toList();
          final pool = recent.length >= 5 ? recent : items;
          // Türkçe özeti yazılmış olanlar önde, sonra oy sayısına göre.
          pool.sort((a, b) {
            final tr = (b.titleTr != null ? 1 : 0) - (a.titleTr != null ? 1 : 0);
            return tr != 0 ? tr : b.upvotes.compareTo(a.upvotes);
          });
          return _Expandable<PaperInfo>(
            items: pool.take(30).toList(),
            builder: (p) => _Card(
              label: p.title,
              onTap: () => openExternal(ref, p.url),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(p.title, style: t.serif(t.rem(0.875), height: 1.35)),
                  if (p.titleTr != null) ...[
                    SizedBox(height: t.rem(0.125)),
                    Text(
                      p.titleOriginal,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: t.mono(9.5, color: t.c.textMuted, italic: true),
                    ),
                  ],
                  SizedBox(height: t.rem(0.375)),
                  Text(
                    p.summaryTr ?? p.abstractOriginal,
                    maxLines: p.summaryTr != null ? null : 3,
                    overflow: p.summaryTr != null ? null : TextOverflow.ellipsis,
                    style: t.text(t.rem(0.75), color: t.c.textBody, height: 1.6),
                  ),
                  SizedBox(height: t.rem(0.375)),
                  Text('${p.upvotes} oy · ${Fmt.ago(p.publishedAt)}', style: t.mono(10, color: t.c.textMuted)),
                ],
              ),
            ),
          );
        }, empty: 'Şu an listelenecek makale yok.'),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Siber güvenlik
// ---------------------------------------------------------------------------

class CvePanel extends ConsumerWidget {
  const CvePanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tp;
    final min = ref.watch(cvssMinProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PanelTitle(
          title: 'Yeni Güvenlik Açıkları',
          caption:
              'NVD’de son günlerde yayımlanan kritik, yüksek ve orta seviyeli açıklar. Kimi zaman 7 puanlık bir açık da '
              'sizin için kritik olabilir: gösterilecek en düşük CVSS puanını aşağıdan seçin. Dokununca NVD kaydı açılır.',
        ),
        SizedBox(height: t.rem(0.625)),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ChoiceButton(
                label: 'Tümü',
                selected: min == null,
                onTap: () => ref.read(cvssMinProvider.notifier).set(null),
              ),
              for (final option in CvssMinController.options) ...[
                SizedBox(width: t.rem(0.375)),
                ChoiceButton(
                  label: '$option+',
                  selected: min == option,
                  onTap: () => ref.read(cvssMinProvider.notifier).set(option),
                ),
              ],
            ],
          ),
        ),
        _state<CveInfo>(context, ref.watch(cvesProvider), (all) {
          final items = min == null ? all : all.where((c) => c.score >= min).toList();
          if (items.isEmpty) {
            return Padding(
              padding: EdgeInsets.symmetric(vertical: t.rem(1)),
              child: Text(
                'CVSS puanı $min ve üzeri yeni açık yok. Eşiği düşürerek diğer açıkları görebilirsiniz.',
                textAlign: TextAlign.center,
                style: t.text(t.rem(0.75), color: t.c.textMuted, height: 1.6),
              ),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: t.rem(0.5)),
              Text(
                min == null
                    ? '${items.length} açık listeleniyor (kritik, yüksek ve orta)'
                    : 'CVSS $min ve üzeri ${items.length} açık listeleniyor',
                style: t.mono(10, color: t.c.textMuted),
              ),
              _Expandable<CveInfo>(
                // Eşik değişince liste baştan (kapalı) gösterilir.
                key: ValueKey(min),
                items: items,
                builder: (c) => _CveCard(cve: c),
              ),
            ],
          );
        }, empty: 'Son günlerde yeni açık yayımlanmadı.'),
      ],
    );
  }
}

/// Seviyenin rengi: kritik ve yüksek kırmızı tonlar, orta turuncu, düşük gri.
Color _severityColor(Tp t, CvssSeverity severity) => switch (severity) {
  CvssSeverity.critical => t.c.danger,
  CvssSeverity.high => Color.lerp(t.c.danger, const Color(0xFFE8711A), 0.45)!,
  CvssSeverity.medium => const Color(0xFFB7791F),
  CvssSeverity.low => t.c.textMuted,
};

class _CveCard extends ConsumerWidget {
  const _CveCard({required this.cve});

  final CveInfo cve;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tp;
    final c = cve;
    final color = _severityColor(t, c.severity);
    return _Card(
      label: '${c.id}, CVSS ${c.score.toStringAsFixed(1)} ${c.severity.label}',
      onTap: () => openExternal(ref, c.url),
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
                      color: color,
                      textColor: Colors.white,
                    ),
                    if (c.kev) const _Pill('KEV', border: true),
                  ],
                ),
              ),
              SizedBox(width: t.rem(0.375)),
              Text(Fmt.ago(c.publishedAt), style: t.mono(10, color: t.c.textMuted)),
            ],
          ),
          if (c.title != null) ...[
            SizedBox(height: t.rem(0.375)),
            Text(c.title!, style: t.text(t.rem(0.8125), weight: FontWeight.w700, height: 1.35)),
          ],
          SizedBox(height: t.rem(0.25)),
          Text(c.summary, style: t.text(t.rem(0.75), color: t.c.textBody, height: 1.6)),
        ],
      ),
    );
  }
}

class KevPanel extends ConsumerWidget {
  const KevPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tp;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PanelTitle(
          title: 'Aktif Olarak Sömürülen Açıklar',
          caption: 'CISA’nın saldırılarda kullanıldığını doğruladığı açıklar (KEV); en son eklenenler en üstte.',
        ),
        _state<KevInfo>(
          context,
          ref.watch(kevProvider),
          (items) => _Expandable<KevInfo>(
            items: items,
            builder: (k) => _Card(
              label: k.cveId,
              onTap: () => openExternal(ref, k.url),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: t.rem(0.5),
                    runSpacing: t.rem(0.25),
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(k.cveId, style: t.mono(11, weight: FontWeight.w700)),
                      if (k.ransomware)
                        _Pill('Fidye yazılımında kullanıldı', color: t.c.danger, textColor: Colors.white),
                    ],
                  ),
                  SizedBox(height: t.rem(0.25)),
                  Text('${k.vendor} · ${k.product}', style: t.mono(10, color: t.c.textMuted)),
                  SizedBox(height: t.rem(0.375)),
                  Text(k.name, style: t.text(t.rem(0.8125), weight: FontWeight.w700, height: 1.35)),
                  if (k.description.isNotEmpty) ...[
                    SizedBox(height: t.rem(0.25)),
                    Text(k.description, style: t.text(t.rem(0.75), color: t.c.textBody, height: 1.6)),
                  ],
                  SizedBox(height: t.rem(0.375)),
                  Text(
                    'Listeye eklendi: ${Fmt.longDate(k.dateAdded)}'
                    '${k.dueDate != null ? ' · Kurumlar için son tarih: ${Fmt.longDate(k.dueDate!)}' : ''}',
                    style: t.mono(9.5, color: t.c.textMuted),
                  ),
                ],
              ),
            ),
          ),
          empty: 'Listelenecek kayıt yok.',
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Son sürümler, veri setleri, kesintiler
// ---------------------------------------------------------------------------

class ReleasesPanel extends ConsumerWidget {
  const ReleasesPanel({super.key, required this.area, required this.subtopic});

  final Area area;
  final String subtopic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tp;
    final colors = t.c.area(area);
    final value = ref.watch(releasesProvider);
    final items = value.value?.data.where((r) => r.area == area && r.subtopic == subtopic).toList();
    // Bu sekme için hiç sürüm kaydı yoksa bölüm gösterilmez.
    if (items != null && items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(bottom: t.rem(1.25)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const PanelTitle(
            title: 'Son Sürümler',
            caption: 'Bu alandaki önemli araçların en son kararlı sürümleri; dokununca sürüm notları açılır.',
          ),
          if (items == null)
            _state<ReleaseInfo>(context, value, (_) => const SizedBox.shrink(), empty: '')
          else
            _Expandable<ReleaseInfo>(
              items: items,
              initial: 6,
              builder: (r) => _Card(
                label: '${r.name} ${r.version}',
                onTap: () => openExternal(ref, r.url),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Wrap(
                            spacing: t.rem(0.375),
                            runSpacing: t.rem(0.25),
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(r.name, style: t.text(t.rem(0.8125), weight: FontWeight.w700, height: 1.35)),
                              _Pill(r.version, color: colors.bg, textColor: colors.text),
                            ],
                          ),
                          SizedBox(height: t.rem(0.25)),
                          Text(r.desc, style: t.text(t.rem(0.7), color: t.c.textMuted, height: 1.5)),
                        ],
                      ),
                    ),
                    SizedBox(width: t.rem(0.5)),
                    Text(Fmt.ago(r.publishedAt), style: t.mono(9.5, color: t.c.textMuted)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class DatasetsPanel extends ConsumerWidget {
  const DatasetsPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tp;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PanelTitle(
          title: 'Öne Çıkan Veri Setleri',
          caption: 'Hugging Face’te son günlerde en çok ilgi gören veri setleri; dokununca veri seti sayfası açılır.',
        ),
        _state<DatasetInfo>(
          context,
          ref.watch(datasetsProvider),
          (items) => _Expandable<DatasetInfo>(
            items: items,
            builder: (d) => _Card(
              label: d.name,
              onTap: () => openExternal(ref, d.url),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          d.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.text(t.rem(0.875), weight: FontWeight.w700, height: 1.3),
                        ),
                      ),
                      Text('${compactCount(d.likes)} beğeni', style: t.mono(10, color: t.c.textMuted)),
                    ],
                  ),
                  SizedBox(height: t.rem(0.25)),
                  Text(
                    [
                      d.author,
                      '${compactCount(d.downloads)} indirme',
                      if (d.size != null) d.size!,
                      if (d.license != null) d.license!,
                    ].join(' · '),
                    style: t.mono(10, color: t.c.textMuted),
                  ),
                  if (d.summary != null) ...[
                    SizedBox(height: t.rem(0.375)),
                    Text(
                      d.summary!,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: t.text(t.rem(0.75), color: t.c.textBody, height: 1.6),
                    ),
                  ],
                  if (d.tasks.isNotEmpty) ...[
                    SizedBox(height: t.rem(0.375)),
                    Wrap(
                      spacing: t.rem(0.25),
                      runSpacing: t.rem(0.25),
                      children: [for (final task in d.tasks) _Pill(task, border: true)],
                    ),
                  ],
                ],
              ),
            ),
          ),
          empty: 'Şu an listelenecek veri seti yok.',
        ),
      ],
    );
  }
}

class IncidentsPanel extends ConsumerWidget {
  const IncidentsPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tp;
    return Padding(
      padding: EdgeInsets.only(bottom: t.rem(1.25)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const PanelTitle(
            title: 'Son Kesintiler',
            caption:
                'AWS, Google Cloud, Azure, Cloudflare, GitHub ve diğer platformların durum sayfalarındaki son yedi günün kesintileri.',
          ),
          _state<IncidentInfo>(
            context,
            ref.watch(incidentsProvider),
            (items) => _Expandable<IncidentInfo>(
              items: items,
              builder: (i) {
                final ongoing = i.status == IncidentStatus.ongoing;
                return _Card(
                  label: i.title,
                  onTap: () => openExternal(ref, i.url),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Wrap(
                              spacing: t.rem(0.5),
                              runSpacing: t.rem(0.25),
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(i.provider, style: t.mono(11, weight: FontWeight.w700)),
                                _Pill(
                                  ongoing ? 'Sürüyor' : 'Çözüldü',
                                  color: ongoing ? t.c.danger : t.c.area(Area.data).bg,
                                  textColor: Colors.white,
                                ),
                              ],
                            ),
                          ),
                          SizedBox(width: t.rem(0.375)),
                          Text(Fmt.ago(i.startedAt), style: t.mono(10, color: t.c.textMuted)),
                        ],
                      ),
                      SizedBox(height: t.rem(0.375)),
                      Text(i.title, style: t.text(t.rem(0.8125), weight: FontWeight.w600, height: 1.4)),
                    ],
                  ),
                );
              },
            ),
            empty: 'Son yedi günde kayıtlı kesinti yok.',
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Oyun Geliştirme: popüler oyunlar (Steam)
// ---------------------------------------------------------------------------

class GamesPanel extends ConsumerWidget {
  const GamesPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tp;
    final value = ref.watch(gamesProvider);
    Widget section(String title, String caption, GameList list) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PanelTitle(title: title, caption: caption),
        _state<GameInfo>(context, value, (all) {
          final items = all.where((g) => g.list == list).toList();
          if (items.isEmpty) {
            return Padding(
              padding: EdgeInsets.symmetric(vertical: t.rem(1)),
              child: Text(
                'Liste şu an alınamadı.',
                textAlign: TextAlign.center,
                style: t.text(t.rem(0.75), color: t.c.textMuted, height: 1.6),
              ),
            );
          }
          return _Expandable<GameInfo>(
            items: items,
            initial: 5,
            builder: (g) => _GameCard(game: g),
          );
        }, empty: 'Liste şu an alınamadı.'),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        section(
          'Steam’de Çok Satanlar',
          'Bu hafta en çok satan oyunlar; yeni çıkanlar “Yeni” etiketiyle. Oyuncuların neyi sevdiğini görmek, '
              'yeni bir oyun fikrinde yön bulmayı kolaylaştırır. Dokununca Steam sayfası açılır.',
          GameList.topSeller,
        ),
        SizedBox(height: t.rem(1.25)),
        section(
          'En Çok Oynananlar',
          'Steam’de son günün en yüksek eş zamanlı oyuncu sayısına göre sıralama.',
          GameList.mostPlayed,
        ),
      ],
    );
  }
}

class _GameCard extends ConsumerWidget {
  const _GameCard({required this.game});

  final GameInfo game;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tp;
    final g = game;
    final colors = t.c.area(Area.gamedev);
    final now = ref.watch(clockProvider)();
    return Press(
      onTap: () => openExternal(ref, g.url),
      pressedOpacity: 0.9,
      semanticLabel: '${g.rank}. ${g.name}',
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: t.c.bgCard,
          borderRadius: BorderRadius.circular(t.rem(1)),
          border: Border.all(color: t.c.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Steam başlık görseli 460×215 oranındadır.
            AspectRatio(
              aspectRatio: 460 / 215,
              child: NewsImage(url: g.imageUrl, area: Area.gamedev),
            ),
            Padding(
              padding: EdgeInsets.all(t.rem(0.875)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: t.rem(0.375),
                    runSpacing: t.rem(0.25),
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '#${g.rank}',
                        style: t.mono(11, weight: FontWeight.w700, color: t.c.accent),
                      ),
                      Text(g.name, style: t.text(t.rem(0.8125), weight: FontWeight.w700, height: 1.35)),
                      if (g.isNew(now)) _Pill('Yeni', color: colors.bg, textColor: colors.text),
                      if (g.free) const _Pill('Ücretsiz', border: true),
                    ],
                  ),
                  SizedBox(height: t.rem(0.25)),
                  Text(
                    [
                      if (g.genres.isNotEmpty) g.genres.join(', '),
                      if (g.releasedAt != null) Fmt.longDate(g.releasedAt!),
                      if (g.peakPlayers != null) '${compactCount(g.peakPlayers!)} eş zamanlı oyuncu',
                    ].join(' · '),
                    style: t.mono(10, color: t.c.textMuted),
                  ),
                  if (g.summary.isNotEmpty) ...[
                    SizedBox(height: t.rem(0.375)),
                    Text(g.summary, style: t.text(t.rem(0.75), color: t.c.textBody, height: 1.6)),
                  ],
                  if (g.developers.isNotEmpty) ...[
                    SizedBox(height: t.rem(0.375)),
                    Text('Geliştirici: ${g.developers.join(', ')}', style: t.mono(9.5, color: t.c.textMuted)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
