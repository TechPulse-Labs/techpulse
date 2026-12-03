import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/areas.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/feed_logic.dart';
import '../../state/providers.dart';
import '../home/filter_sheet.dart';
import '../widgets/common.dart';
import '../widgets/tp_glyphs.dart';
import '../widgets/tp_icon.dart';

/// Alan sayfası: dört alt başlık sekmesi, sekmenin açıklaması ve o alt başlıktaki haberler.
class TopicHub extends ConsumerWidget {
  const TopicHub({super.key, required this.area});

  final Area area;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tp;
    final tabIndex = ref.watch(navProvider.select((n) => n.hubTab)).clamp(0, area.subtopics.length - 1);
    final tab = area.subtopics[tabIndex];
    final filter = ref.watch(hubFilterProvider);
    final now = ref.watch(clockProvider)();
    final items = hubItems(
      ref.watch(articlesProvider),
      area: area,
      subtopic: tab.name,
      time: filter.time,
      sort: filter.sort,
      now: now,
    );
    final small = t.text(11, color: t.c.textMuted, height: 1.625);

    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
      child: ListView(
        padding: EdgeInsets.zero,
        physics: const ClampingScrollPhysics(),
        children: [
          Container(
            padding: EdgeInsets.fromLTRB(t.rem(1.25), t.rem(0.75), t.rem(1.25), t.rem(0.625)),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: t.c.border)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Press(
                      onTap: () => ref.read(navProvider.notifier).closeHub(),
                      semanticLabel: 'Keşfet',
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TpIcon(TpGlyphs.arrowLeft, size: 14, color: t.c.textMuted),
                          SizedBox(width: t.rem(0.375)),
                          Text(
                            'Keşfet',
                            style: t.text(t.rem(0.75), weight: FontWeight.w500, color: t.c.textMuted, height: 1 / 0.75),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    IconBoxButton(
                      glyph: TpGlyphs.sliders,
                      iconSize: 14,
                      padding: t.rem(0.375),
                      radius: t.rem(0.5),
                      dot: filter.active,
                      dotInset: t.rem(0.25),
                      tooltip: 'Sırala ve Filtrele',
                      onTap: () => showFilterSheet(
                        context,
                        title: 'Bölüm Filtresi',
                        initial: filter,
                        onApply: (f) => ref.read(hubFilterProvider.notifier).set(f),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: t.rem(0.625)),
                Text(
                  area.label,
                  style: t.text(t.rem(1.125), weight: FontWeight.w700, tracking: Tp.tight, height: 1.75 / 1.125),
                ),
                SizedBox(height: t.rem(0.625) + t.rem(0.125)),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (var i = 0; i < area.subtopics.length; i++) ...[
                        if (i > 0) SizedBox(width: t.rem(1)),
                        Press(
                          onTap: () => ref.read(navProvider.notifier).selectHubTab(i),
                          child: Container(
                            padding: EdgeInsets.only(bottom: t.rem(0.375)),
                            decoration: BoxDecoration(
                              border: Border(
                                bottom: BorderSide(color: i == tabIndex ? t.c.accent : Colors.transparent, width: 2),
                              ),
                            ),
                            child: Text(
                              area.subtopics[i].name,
                              style: t.text(
                                t.rem(0.75),
                                weight: i == tabIndex ? FontWeight.w700 : FontWeight.w500,
                                color: i == tabIndex ? t.c.accent : t.c.textMuted,
                                height: 1 / 0.75,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(t.rem(1.25), t.rem(1), t.rem(1.25), t.rem(1.5)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: EdgeInsets.all(t.rem(0.75)),
                  decoration: BoxDecoration(
                    color: t.c.bgSubtle,
                    borderRadius: BorderRadius.circular(t.rem(0.75)),
                    border: Border.all(color: t.c.border),
                  ),
                  child: Text.rich(
                    TextSpan(
                      style: small,
                      children: [
                        TextSpan(
                          text: '${tab.name}:',
                          style: TextStyle(fontWeight: FontWeight.w700, color: t.c.accent),
                        ),
                        TextSpan(text: ' ${tab.desc}'),
                      ],
                    ),
                  ),
                ),
                if (items.isEmpty)
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: t.rem(3), horizontal: t.rem(1)),
                    child: Text(
                      'Seçili kriterlere uygun yeni içerik bulunmuyor.',
                      textAlign: TextAlign.center,
                      style: t.text(t.rem(0.75), color: t.c.textMuted, height: 1.625),
                    ),
                  )
                else
                  for (final item in items) ...[
                    SizedBox(height: t.rem(1)),
                    _HubCard(
                      item: item,
                      tabName: tab.name,
                      onTap: () => ref.read(navProvider.notifier).openDetail(item),
                    ),
                  ],
              ],
            ),
          ),
          const BottomSpacer(),
        ],
      ),
    );
  }
}

class _HubCard extends StatelessWidget {
  const _HubCard({required this.item, required this.tabName, required this.onTap});

  final NewsItem item;
  final String tabName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    return Press(
      onTap: onTap,
      pressedOpacity: 0.9,
      child: Container(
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
                if (item.area != null) AreaBadge(item.area!),
                SizedBox(width: t.rem(0.5)),
                Flexible(
                  child: Text(
                    '• $tabName',
                    overflow: TextOverflow.ellipsis,
                    style: t.mono(10, color: t.c.textMuted),
                  ),
                ),
              ],
            ),
            SizedBox(height: t.rem(0.375)),
            Text(item.title, style: t.serif(t.rem(0.875), height: 1.375)),
            SizedBox(height: t.rem(0.375)),
            Text(item.desc, style: t.text(t.rem(0.75), color: t.c.textMuted, height: 1.625)),
          ],
        ),
      ),
    );
  }
}
