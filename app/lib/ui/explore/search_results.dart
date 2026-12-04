import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/areas.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/hub_models.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../../state/search.dart';
import '../widgets/common.dart';
import '../widgets/tp_glyphs.dart';
import '../widgets/tp_icon.dart';
import 'hub_panels.dart';
import 'owasp.dart';

/// Keşfet aramasının sonuçları: haberler ve yazılar, alanlar ve konular, modeller, makaleler, güvenlik açıkları,
/// son sürümler, veri setleri, popüler oyunlar, kesintiler ve OWASP Top 10 riskleri; her biri kendi başlığı altında.
/// Haberler uygulamada, diğer kayıtlar kaynağında açılır.
class SearchResults extends ConsumerWidget {
  const SearchResults({super.key, required this.query});

  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tp;
    final tokens = Search.tokens(query);
    final nav = ref.read(navProvider.notifier);
    List<T> data<T>(AsyncValue<dynamic> value) => (value.value?.data as List<T>?) ?? const [];

    final news = Search.news(ref.watch(articlesProvider), query);

    // Alanlar ve alt başlıklar (alan sayfasında ilgili sekme açılır).
    final topics = <(Area, int, String, String)>[];
    for (final area in Area.topicOrder) {
      final tabs = hubTabs(area);
      for (var i = 0; i < tabs.length; i++) {
        final tab = tabs[i];
        final name = i == 0 ? area.label : tab.name;
        topics.add((area, i, name, i == 0 ? 'Alan' : area.label));
      }
    }
    final topicHits = Search.run(topics, tokens, primary: (x) => x.$3, secondary: (x) => x.$4);

    final models = Search.run(
      data<ModelInfo>(ref.watch(modelsProvider)),
      tokens,
      primary: (m) => '${m.name}\n${m.id}',
      secondary: (m) => '${m.author}\n${m.task}\n${m.summary ?? ''}',
    );
    final papers = Search.run(
      data<PaperInfo>(ref.watch(papersProvider)),
      tokens,
      primary: (p) => '${p.title}\n${p.titleOriginal}',
      secondary: (p) => p.summaryTr ?? p.abstractOriginal,
    );
    final cves = Search.run(
      data<CveInfo>(ref.watch(cvesProvider)),
      tokens,
      primary: (c) => '${c.id}\n${c.title ?? ''}',
      secondary: (c) => '${c.summary}\n${c.severity.label}',
    );
    final kev = Search.run(
      data<KevInfo>(ref.watch(kevProvider)),
      tokens,
      primary: (k) => '${k.cveId}\n${k.name}',
      secondary: (k) => '${k.vendor}\n${k.product}\n${k.description}',
    );
    final releases = Search.run(
      data<ReleaseInfo>(ref.watch(releasesProvider)),
      tokens,
      primary: (r) => '${r.name} ${r.version}',
      secondary: (r) => '${r.desc}\n${r.area.label}\n${r.subtopic}',
    );
    final datasets = Search.run(
      data<DatasetInfo>(ref.watch(datasetsProvider)),
      tokens,
      primary: (d) => '${d.name}\n${d.id}',
      secondary: (d) => '${d.author}\n${d.tasks.join(' ')}\n${d.summary ?? ''}',
    );
    final games = Search.run(
      {for (final g in data<GameInfo>(ref.watch(gamesProvider))) g.id: g}.values,
      tokens,
      primary: (g) => g.name,
      secondary: (g) => '${g.genres.join(' ')}\n${g.developers.join(' ')}\n${g.summary}',
    );
    final incidents = Search.run(
      data<IncidentInfo>(ref.watch(incidentsProvider)),
      tokens,
      primary: (i) => i.title,
      secondary: (i) => i.provider,
    );
    final owasp = Search.run(
      [
        for (final e in kOwaspEditions)
          for (final r in e.risks) (e.year, r),
      ],
      tokens,
      primary: (x) => '${x.$2.tr}\n${x.$2.en}\n${x.$2.code}',
      secondary: (x) => 'owasp ${x.$1}\n${x.$2.desc}',
    );

    final total =
        news.length +
        topicHits.length +
        models.length +
        papers.length +
        cves.length +
        kev.length +
        releases.length +
        datasets.length +
        games.length +
        incidents.length +
        owasp.length;

    if (total == 0) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: t.rem(2.5), horizontal: t.rem(1)),
        child: Text(
          '“${query.trim()}” için sonuç bulunamadı.\nFarklı bir kelime ya da kısaltma deneyin (ör. CVE numarası, model, oyun ya da araç adı).',
          textAlign: TextAlign.center,
          style: t.text(t.rem(0.75), color: t.c.textMuted, height: 1.625),
        ),
      );
    }

    final groups = <Widget>[
      if (news.isNotEmpty)
        _Group<NewsItem>(
          title: 'Haberler ve Yazılar',
          items: news,
          builder: (n) => _Row(
            leading: [
              if (n.area != null) AreaBadge(n.area!, style: BadgeStyle.trending),
              if (n.isArticle) const _Tag('YAZI'),
            ],
            title: n.title,
            subtitle: '${n.sourceName} · ${Fmt.ago(n.publishedAt)}',
            onTap: () => nav.openDetail(n),
          ),
        ),
      if (topicHits.isNotEmpty)
        _Group<(Area, int, String, String)>(
          title: 'Alanlar ve Konular',
          items: topicHits,
          builder: (x) => _Row(
            leading: [AreaBadge(x.$1, style: BadgeStyle.trending)],
            title: x.$3,
            subtitle: x.$2 == 0 ? 'Alan sayfasını aç' : '${x.$1.label} alanında sekme',
            onTap: () => nav.openHub(x.$1, tab: x.$2),
          ),
        ),
      if (models.isNotEmpty)
        _Group<ModelInfo>(
          title: 'Modeller',
          items: models,
          builder: (m) => _Row(
            leading: const [_Tag('MODEL')],
            title: m.name,
            subtitle: [m.author, if (m.task.isNotEmpty) m.task].join(' · '),
            external: true,
            onTap: () => openExternal(ref, m.url),
          ),
        ),
      if (papers.isNotEmpty)
        _Group<PaperInfo>(
          title: 'Makaleler',
          items: papers,
          builder: (p) => _Row(
            leading: const [_Tag('MAKALE')],
            title: p.title,
            subtitle: '${p.upvotes} oy · ${Fmt.ago(p.publishedAt)}',
            external: true,
            onTap: () => openExternal(ref, p.url),
          ),
        ),
      if (cves.isNotEmpty || kev.isNotEmpty)
        _Group<(String, String, String, String)>(
          title: 'Güvenlik Açıkları',
          items: [
            for (final c in cves)
              (
                c.id,
                c.title ?? c.summary,
                'CVSS ${c.score.toStringAsFixed(1)} · ${c.severity.label} · ${Fmt.ago(c.publishedAt)}',
                c.url,
              ),
            for (final k in kev)
              if (!cves.any((c) => c.id == k.cveId))
                (k.cveId, k.name, 'Aktif olarak sömürülüyor (CISA KEV) · ${k.vendor} ${k.product}', k.url),
          ],
          builder: (x) => _Row(
            leading: [_Tag(x.$1)],
            title: x.$2,
            subtitle: x.$3,
            external: true,
            onTap: () => openExternal(ref, x.$4),
          ),
        ),
      if (releases.isNotEmpty)
        _Group<ReleaseInfo>(
          title: 'Son Sürümler',
          items: releases,
          builder: (r) => _Row(
            leading: [AreaBadge(r.area, style: BadgeStyle.trending)],
            title: '${r.name} ${r.version}',
            subtitle: '${r.desc} · ${Fmt.ago(r.publishedAt)}',
            external: true,
            onTap: () => openExternal(ref, r.url),
          ),
        ),
      if (datasets.isNotEmpty)
        _Group<DatasetInfo>(
          title: 'Veri Setleri',
          items: datasets,
          builder: (d) => _Row(
            leading: const [_Tag('VERİ SETİ')],
            title: d.name,
            subtitle: [d.author, if (d.tasks.isNotEmpty) d.tasks.take(2).join(', ')].join(' · '),
            external: true,
            onTap: () => openExternal(ref, d.url),
          ),
        ),
      if (games.isNotEmpty)
        _Group<GameInfo>(
          title: 'Popüler Oyunlar',
          items: games,
          builder: (g) => _Row(
            leading: const [_Tag('OYUN')],
            title: g.name,
            subtitle: [
              g.list == GameList.topSeller ? 'Steam’de çok satanlar #${g.rank}' : 'En çok oynananlar #${g.rank}',
              if (g.genres.isNotEmpty) g.genres.join(', '),
            ].join(' · '),
            external: true,
            onTap: () => openExternal(ref, g.url),
          ),
        ),
      if (incidents.isNotEmpty)
        _Group<IncidentInfo>(
          title: 'Kesintiler',
          items: incidents,
          builder: (i) => _Row(
            leading: const [_Tag('KESİNTİ')],
            title: i.title,
            subtitle: '${i.provider} · ${Fmt.ago(i.startedAt)}',
            external: i.url.isNotEmpty,
            onTap: () => openExternal(ref, i.url),
          ),
        ),
      if (owasp.isNotEmpty)
        _Group<(int, OwaspRisk)>(
          title: 'OWASP Top 10',
          items: owasp,
          builder: (x) => _Row(
            leading: [_Tag('${x.$2.code} · ${x.$1}')],
            title: x.$2.tr,
            subtitle: x.$2.en,
            onTap: () {
              final tabs = hubTabs(Area.security);
              nav.openHub(Area.security, tab: tabs.indexWhere((tab) => tab.owasp));
            },
          ),
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('$total sonuç', style: t.mono(10.5, color: t.c.textMuted)),
        for (final g in groups) ...[SizedBox(height: t.rem(1)), g],
      ],
    );
  }
}

/// Başlık, sayı ve ilk 5 sonuç; "Tümünü göster" ile hepsi.
class _Group<T> extends StatefulWidget {
  const _Group({required this.title, required this.items, required this.builder});

  final String title;
  final List<T> items;
  final Widget Function(T item) builder;

  @override
  State<_Group<T>> createState() => _GroupState<T>();
}

class _GroupState<T> extends State<_Group<T>> {
  static const _initial = 5;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final shown = _all ? widget.items : widget.items.take(_initial).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                Fmt.upper(widget.title),
                style: t.text(t.rem(0.75), weight: FontWeight.w700, tracking: Tp.wider, height: 1 / 0.75),
              ),
            ),
            Text(
              '${widget.items.length}',
              style: t.mono(10.5, weight: FontWeight.w700, color: t.c.accent),
            ),
          ],
        ),
        SizedBox(height: t.rem(0.5)),
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: t.c.bgCard,
            borderRadius: BorderRadius.circular(t.rem(1)),
            border: Border.all(color: t.c.border),
          ),
          child: Column(
            children: [
              for (var i = 0; i < shown.length; i++)
                DecoratedBox(
                  decoration: BoxDecoration(
                    border: i == 0 ? null : Border(top: BorderSide(color: t.c.border)),
                  ),
                  child: widget.builder(shown[i]),
                ),
            ],
          ),
        ),
        if (widget.items.length > _initial)
          Press(
            onTap: () => setState(() => _all = !_all),
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: t.rem(0.5)),
              child: Text(
                _all ? 'Daha az göster ‹' : 'Tümünü göster (${widget.items.length}) ›',
                textAlign: TextAlign.center,
                style: t.mono(11, color: t.c.textMuted),
              ),
            ),
          ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.leading,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.external = false,
  });

  final List<Widget> leading;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  /// Kaynağında (tarayıcıda) açılır.
  final bool external;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    return Press(
      onTap: onTap,
      pressedOpacity: 0.85,
      child: Padding(
        padding: EdgeInsets.all(t.rem(0.75)),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (leading.isNotEmpty) ...[
                    Wrap(
                      spacing: t.rem(0.375),
                      runSpacing: t.rem(0.25),
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: leading,
                    ),
                    SizedBox(height: t.rem(0.25)),
                  ],
                  Text(
                    title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: t.text(t.rem(0.75), weight: FontWeight.w700, height: 1.375),
                  ),
                  if (subtitle.isNotEmpty) ...[
                    SizedBox(height: t.rem(0.125)),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: t.text(10.5, color: t.c.textMuted, height: 1.45),
                    ),
                  ],
                ],
              ),
            ),
            SizedBox(width: t.rem(0.5)),
            external
                ? TpIcon(TpGlyphs.externalLink, size: 13, color: t.c.textMuted)
                : TpIcon(TpGlyphs.chevronRight, size: 14, color: t.c.textMuted),
          ],
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: t.rem(0.375), vertical: t.rem(0.0625)),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(t.rem(0.25)),
        border: Border.all(color: t.c.border),
      ),
      child: Text(
        text,
        style: t.mono(9, weight: FontWeight.w700, color: t.c.textMuted, height: 1.5),
      ),
    );
  }
}
