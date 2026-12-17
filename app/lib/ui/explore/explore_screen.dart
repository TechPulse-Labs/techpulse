import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/areas.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/custom_areas.dart';
import '../../state/feed_logic.dart';
import '../../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/tp_glyphs.dart';
import '../topic_picker.dart';
import '../widgets/tp_icon.dart';
import 'custom_hub.dart';
import 'search_results.dart';
import 'topic_hub.dart';

/// Keşfet: uygulamanın tamamında arama, "Bu Hafta Ne Değişti?", on alan ve kendi alanları, "Şu an popüler" ve
/// "Gündemdeki konular".
class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key});

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  bool _briefOpen = false;
  bool _allPopular = false;
  bool _allTrending = false;

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _addTopics(List<CustomArea> current, List<Area> interests) async {
    final result = await showTopicPicker(context, selected: current, areas: interests.toSet());
    if (result == null || !mounted) return;
    ref.read(customAreasProvider.notifier).set(result);
  }

  @override
  Widget build(BuildContext context) {
    final hub = ref.watch(navProvider.select((n) => n.hubArea));
    final customHub = ref.watch(navProvider.select((n) => n.hubCustom));
    final customAreas = ref.watch(customAreasProvider);
    listenTabTop(ref, AppTab.explore, _scroll);
    if (hub != null) return TopicHub(area: hub);
    if (customHub != null) {
      final area = customAreas.where((a) => a.id == customHub).firstOrNull;
      if (area != null) return CustomTopicHub(area: area);
      // Alan kaldırıldıysa sayfa kapanır.
      WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(navProvider.notifier).closeHub());
    }
    final t = context.tp;
    final q = Fmt.lower(_search.text.trim());
    final articles = ref.watch(articlesProvider);
    final weekly = ref.watch(weeklyDataProvider);
    final interests = ref.watch(settingsProvider.select((s) => s.interests));
    final now = ref.watch(clockProvider)();

    final popularAll = popular(articles, now);
    final popularShown = popularAll.take(_allPopular ? 10 : 5).toList();
    final trendAll = trendingTopics(articles, weekly, now);
    final trendShown = _allTrending ? trendAll.take(20).toList() : trendAll.take(5).toList();

    final h2 = t.text(t.rem(0.75), weight: FontWeight.w700, tracking: Tp.wider, height: 1 / 0.75);
    final sectionGap = SizedBox(height: t.rem(1.25));

    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
      child: ListView(
        controller: _scroll,
        padding: EdgeInsets.zero,
        physics: const ClampingScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          Container(
            padding: EdgeInsets.fromLTRB(t.rem(1.25), t.rem(0.75), t.rem(1.25), t.rem(0.75)),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: t.c.border)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Keşfet',
                  style: t.text(t.rem(1.125), weight: FontWeight.w700, tracking: Tp.tight, height: 1.75 / 1.125),
                ),
                SizedBox(height: t.rem(0.625)),
                TpSearchField(
                  controller: _search,
                  hint: 'Haber, yazı ya da konu ara...',
                  iconSize: t.rem(1),
                  leftPadding: t.rem(2.25),
                  onChanged: (_) => setState(() {}),
                ),
              ],
            ),
          ),
          // Arama: haberler, yazılar, alanlar ve konular (alan sekmeleri) ve OWASP riskleri aranır; Keşfet'in
          // bölümleri arama süresince gizlenir.
          if (q.isNotEmpty)
            Padding(
              padding: EdgeInsets.fromLTRB(t.rem(1.25), t.rem(1), t.rem(1.25), 0),
              child: SearchResults(query: _search.text),
            )
          else
            Padding(
              padding: EdgeInsets.fromLTRB(t.rem(1.25), t.rem(1), t.rem(1.25), 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _WeeklyBrief(
                    areas: interests.isNotEmpty ? interests : Area.topicOrder,
                    weekly: weekly,
                    open: _briefOpen,
                    onToggle: () => setState(() => _briefOpen = !_briefOpen),
                  ),
                  sectionGap,
                  Text(Fmt.upper('Alanlar'), style: h2),
                  SizedBox(height: t.rem(0.5)),
                  _AreaGrid(areas: Area.exploreOrder, onTap: (a) => ref.read(navProvider.notifier).openHub(a)),
                  SizedBox(height: t.rem(0.625)),
                  _CustomAreaGrid(
                    areas: customAreas,
                    counts: ref.watch(customMatchesProvider).value?.ids,
                    onTap: (a) => ref.read(navProvider.notifier).openCustomHub(a.id),
                    onAdd: () => _addTopics(customAreas, interests),
                  ),
                  sectionGap,
                  Text(Fmt.upper('Şu an popüler'), style: h2),
                  SizedBox(height: t.rem(0.5)),
                  Container(
                    clipBehavior: Clip.antiAlias,
                    padding: EdgeInsets.symmetric(horizontal: t.rem(0.875)),
                    decoration: BoxDecoration(
                      color: t.c.bgCard,
                      borderRadius: BorderRadius.circular(t.rem(1)),
                      border: Border.all(color: t.c.border),
                    ),
                    child: Column(
                      children: [
                        for (var i = 0; i < popularShown.length; i++)
                          _PopularRow(
                            rank: i + 1,
                            item: popularShown[i],
                            first: i == 0,
                            onTap: () => ref.read(navProvider.notifier).openDetail(popularShown[i]),
                          ),
                      ],
                    ),
                  ),
                  if (popularAll.length > 5)
                    _MoreButton(open: _allPopular, onTap: () => setState(() => _allPopular = !_allPopular)),
                  sectionGap,
                  Text(Fmt.upper('Gündemdeki konular'), style: h2),
                  SizedBox(height: t.rem(0.5)),
                  if (trendShown.isNotEmpty)
                    Container(
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: t.c.bgCard,
                        borderRadius: BorderRadius.circular(t.rem(1)),
                        border: Border.all(color: t.c.border),
                      ),
                      child: Column(
                        children: [
                          for (var i = 0; i < trendShown.length; i++)
                            _TrendRow(
                              rank: i + 1,
                              topic: trendShown[i],
                              first: i == 0,
                              onTap: () {
                                final topic = trendShown[i];
                                // Sekmeler: 0 "Tümü", sonra alt başlıklar.
                                final index = hubTabs(topic.area).indexWhere((s) => s.subtopic == topic.name);
                                ref.read(navProvider.notifier).openHub(topic.area, tab: index < 0 ? 0 : index);
                              },
                            ),
                        ],
                      ),
                    ),
                  if (trendAll.length > 5)
                    _MoreButton(open: _allTrending, onTap: () => setState(() => _allTrending = !_allTrending)),
                ],
              ),
            ),
          const BottomSpacer(),
        ],
      ),
    );
  }
}

class _WeeklyBrief extends StatelessWidget {
  const _WeeklyBrief({required this.areas, required this.weekly, required this.open, required this.onToggle});

  final List<Area> areas;
  final Weekly weekly;
  final bool open;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final muted = t.text(11, color: t.c.textMuted, height: 1.625);
    final withBrief = areas.where(weekly.areas.containsKey).toList();
    final badges = withBrief.isEmpty ? ['güncelleme'] : withBrief.take(3).map((a) => weekly.areas[a]!.badge).toList();
    final spans = <InlineSpan>[TextSpan(text: 'Seçili alanlarınızda (${areas.length} alan) bu hafta ')];
    for (var i = 0; i < badges.length; i++) {
      if (i > 0) spans.add(const TextSpan(text: ', '));
      spans.add(
        TextSpan(
          text: badges[i],
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      );
    }
    spans.add(const TextSpan(text: ' öne çıktı.'));
    return Container(
      padding: EdgeInsets.all(t.rem(0.875)),
      decoration: BoxDecoration(
        color: t.c.bgCard,
        borderRadius: BorderRadius.circular(t.rem(1)),
        border: Border.all(color: t.c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: t.rem(0.375),
                height: t.rem(0.375),
                decoration: BoxDecoration(color: t.c.accent, shape: BoxShape.circle),
              ),
              SizedBox(width: t.rem(0.5)),
              Expanded(
                child: Text(
                  'Bu Hafta Ne Değişti?',
                  style: t.text(11, weight: FontWeight.w700, tracking: Tp.tight),
                ),
              ),
              Press(
                onTap: onToggle,
                semanticLabel: open ? 'Gizle' : 'Göster',
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      open ? 'Gizle' : 'Göster',
                      style: t.mono(10.5, weight: FontWeight.w600, color: t.c.accent),
                    ),
                    SizedBox(width: t.rem(0.25)),
                    // Açıkken aşağı (⌄), kapalıyken sağa bakan ok.
                    TpIcon(
                      open ? TpGlyphs.chevronDown : TpGlyphs.chevronRight,
                      size: 12,
                      color: t.c.accent,
                      strokeWidth: 2.4,
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: t.rem(0.5)),
          Text.rich(TextSpan(style: muted, children: spans)),
          if (open && withBrief.isNotEmpty) ...[
            SizedBox(height: t.rem(0.5)),
            Container(
              padding: EdgeInsets.only(top: t.rem(0.5)),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: t.c.border)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < withBrief.length; i++) ...[
                    if (i > 0) SizedBox(height: t.rem(0.375)),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '•',
                          style: t.mono(11, weight: FontWeight.w700, color: t.c.accent),
                        ),
                        SizedBox(width: t.rem(0.5)),
                        Expanded(
                          child: Text.rich(
                            TextSpan(
                              style: t.text(11),
                              children: [
                                TextSpan(
                                  text: '${withBrief[i].label}:',
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                                TextSpan(text: ' ${weekly.areas[withBrief[i]]!.detail}'),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AreaGrid extends StatelessWidget {
  const _AreaGrid({required this.areas, required this.onTap});

  final List<Area> areas;
  final ValueChanged<Area> onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final rows = <Widget>[];
    for (var i = 0; i < areas.length; i += 2) {
      if (i > 0) rows.add(SizedBox(height: t.rem(0.625)));
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _AreaItem(area: areas[i], onTap: () => onTap(areas[i])),
              ),
              SizedBox(width: t.rem(0.625)),
              Expanded(
                child: i + 1 < areas.length
                    ? _AreaItem(area: areas[i + 1], onTap: () => onTap(areas[i + 1]))
                    : const SizedBox(),
              ),
            ],
          ),
        ),
      );
    }
    return Column(children: rows);
  }
}

/// Kendi alanları (ör. "Node.js") ve "+ Kendi alanını ekle": sabit alanların altında aynı ızgarada.
class _CustomAreaGrid extends StatelessWidget {
  const _CustomAreaGrid({required this.areas, required this.counts, required this.onTap, required this.onAdd});

  final List<CustomArea> areas;

  /// Alan kimliği → haber kimlikleri (hesaplanana kadar null).
  final Map<String, Set<String>>? counts;
  final ValueChanged<CustomArea> onTap;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final cells = <Widget>[
      for (final a in areas) _CustomAreaItem(area: a, count: counts?[a.id]?.length, onTap: () => onTap(a)),
      _AddAreaItem(onTap: onAdd),
    ];
    final rows = <Widget>[];
    for (var i = 0; i < cells.length; i += 2) {
      if (i > 0) rows.add(SizedBox(height: t.rem(0.625)));
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: cells[i]),
              SizedBox(width: t.rem(0.625)),
              Expanded(child: i + 1 < cells.length ? cells[i + 1] : const SizedBox()),
            ],
          ),
        ),
      );
    }
    return Column(children: rows);
  }
}

class _CustomAreaItem extends StatelessWidget {
  const _CustomAreaItem({required this.area, required this.count, required this.onTap});

  final CustomArea area;
  final int? count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final color = t.c.accent;
    return Press(
      onTap: onTap,
      semanticLabel: '${area.label}, kendi alanınız',
      builder: (context, pressed, _) => Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: EdgeInsets.symmetric(horizontal: t.rem(0.75), vertical: t.rem(0.5)),
        decoration: BoxDecoration(
          color: pressed ? Color.lerp(t.c.bgCard, color, 0.12) : t.c.bgCard,
          borderRadius: BorderRadius.circular(t.rem(0.75)),
          border: Border.all(color: color),
        ),
        child: Row(
          children: [
            TpIcon(TpGlyphs.hash, size: t.rem(1), color: color, strokeWidth: 1.9),
            SizedBox(width: t.rem(0.5)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    area.label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: t.text(11, weight: FontWeight.w600, height: 1.25),
                  ),
                  Text(
                    count == null ? 'Kendi alanınız' : '$count haber',
                    style: t.mono(9.5, color: t.c.textMuted, height: 1.5),
                  ),
                ],
              ),
            ),
            SizedBox(width: t.rem(0.5)),
            Opacity(
              opacity: 0.85,
              child: TpIcon(TpGlyphs.chevronRight, size: t.rem(0.875), color: color),
            ),
          ],
        ),
      ),
      child: const SizedBox.shrink(),
    );
  }
}

class _AddAreaItem extends StatelessWidget {
  const _AddAreaItem({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    return Press(
      onTap: onTap,
      semanticLabel: 'Kendi alanını ekle',
      child: CustomPaint(
        painter: DashedBorderPainter(color: t.c.textMuted.withValues(alpha: 0.7), radius: t.rem(0.75)),
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: EdgeInsets.symmetric(horizontal: t.rem(0.75), vertical: t.rem(0.5)),
          child: Row(
            children: [
              TpIcon(TpGlyphs.plus, size: t.rem(1), color: t.c.accent, strokeWidth: 2.2),
              SizedBox(width: t.rem(0.5)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('Kendi alanını ekle', style: t.text(11, weight: FontWeight.w600, height: 1.25)),
                    Text('Ör. Node.js, NoSQL', style: t.mono(9.5, color: t.c.textMuted, height: 1.5)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AreaItem extends StatelessWidget {
  const _AreaItem({required this.area, required this.onTap});

  final Area area;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final dot = t.c.area(area).dot;
    return Press(
      onTap: onTap,
      semanticLabel: area.label,
      builder: (context, pressed, _) => Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: EdgeInsets.symmetric(horizontal: t.rem(0.75), vertical: t.rem(0.625)),
        decoration: BoxDecoration(
          color: pressed ? Color.lerp(t.c.bgCard, dot, 0.12) : t.c.bgCard,
          borderRadius: BorderRadius.circular(t.rem(0.75)),
          border: Border.all(color: dot),
        ),
        child: Row(
          children: [
            TpIcon(areaGlyph(area), size: t.rem(1), color: dot, strokeWidth: 1.9),
            SizedBox(width: t.rem(0.5)),
            Expanded(
              child: Text(area.label, style: t.text(11, weight: FontWeight.w600, height: 1.25)),
            ),
            SizedBox(width: t.rem(0.5)),
            Opacity(
              opacity: 0.85,
              child: TpIcon(TpGlyphs.chevronRight, size: t.rem(0.875), color: dot),
            ),
          ],
        ),
      ),
      child: const SizedBox.shrink(),
    );
  }
}

class _PopularRow extends StatelessWidget {
  const _PopularRow({required this.rank, required this.item, required this.first, required this.onTap});

  final int rank;
  final NewsItem item;
  final bool first;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    return Press(
      onTap: onTap,
      pressedOpacity: 0.85,
      child: Container(
        padding: EdgeInsets.symmetric(vertical: t.rem(0.75)),
        decoration: BoxDecoration(
          border: first ? null : Border(top: BorderSide(color: t.c.border)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.only(top: t.rem(0.125)),
              child: Text(
                '$rank',
                style: t.mono(t.rem(0.75), weight: FontWeight.w700, color: t.c.accent, height: 1 / 0.75),
              ),
            ),
            SizedBox(width: t.rem(0.75)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (item.area != null) AreaBadge(item.area!, style: BadgeStyle.popular),
                  SizedBox(height: t.rem(0.25)),
                  Text(item.title, style: t.text(t.rem(0.75), weight: FontWeight.w700, height: 1.375)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrendRow extends StatelessWidget {
  const _TrendRow({required this.rank, required this.topic, required this.first, required this.onTap});

  final int rank;
  final TrendTopic topic;
  final bool first;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    return Press(
      onTap: onTap,
      pressedOpacity: 0.85,
      child: Container(
        padding: EdgeInsets.all(t.rem(0.875)),
        decoration: BoxDecoration(
          border: first ? null : Border(top: BorderSide(color: t.c.border)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: t.rem(0.375),
                    runSpacing: t.rem(0.25),
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '#$rank',
                        style: t.mono(10, weight: FontWeight.w700, color: t.c.accent),
                      ),
                      AreaBadge(topic.area, style: BadgeStyle.trending),
                      Text('• ${topic.count} gelişme', style: t.mono(10, color: t.c.textMuted)),
                    ],
                  ),
                  SizedBox(height: t.rem(0.25)),
                  Text(topic.name, style: t.text(t.rem(0.75), weight: FontWeight.w700, height: 1.375)),
                  SizedBox(height: t.rem(0.25)),
                  Text(
                    topic.summary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.text(11, color: t.c.textMuted, height: 1.375),
                  ),
                ],
              ),
            ),
            SizedBox(width: t.rem(0.75)),
            Text('›', style: t.text(t.rem(0.875), color: t.c.textMuted)),
          ],
        ),
      ),
    );
  }
}

class _MoreButton extends StatelessWidget {
  const _MoreButton({required this.open, required this.onTap});

  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    return Press(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: t.rem(0.375)),
        child: Text(
          open ? 'Daha az göster ‹' : 'Daha fazla göster ›',
          textAlign: TextAlign.center,
          style: t.mono(11, color: t.c.textMuted),
        ),
      ),
    );
  }
}
