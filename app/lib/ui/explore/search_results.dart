import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/areas.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../../state/search.dart';
import '../widgets/common.dart';
import '../widgets/tp_glyphs.dart';
import '../widgets/tp_icon.dart';
import 'owasp.dart';

/// Keşfet aramasının sonuçları: haberler ve yazılar, alanlar ve konular (alan sekmeleri) ve OWASP Top 10 riskleri; her
/// biri kendi başlığı altında.
class SearchResults extends ConsumerWidget {
  const SearchResults({super.key, required this.query});

  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tp;
    final tokens = Search.tokens(query);
    final nav = ref.read(navProvider.notifier);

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

    final owasp = Search.run(
      [
        for (final e in kOwaspEditions)
          for (final r in e.risks) (e.year, r),
      ],
      tokens,
      primary: (x) => '${x.$2.tr}\n${x.$2.en}\n${x.$2.code}',
      secondary: (x) => 'owasp ${x.$1}\n${x.$2.desc}',
    );

    final total = news.length + topicHits.length + owasp.length;

    if (total == 0) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: t.rem(2.5), horizontal: t.rem(1)),
        child: Text(
          '“${query.trim()}” için sonuç bulunamadı.\nFarklı bir kelime deneyin (ör. bir ürün, şirket ya da teknoloji adı).',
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
  const _Row({required this.leading, required this.title, required this.subtitle, required this.onTap});

  final List<Widget> leading;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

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
            TpIcon(TpGlyphs.chevronRight, size: 14, color: t.c.textMuted),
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
