import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/areas.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/article_opener.dart';
import '../../state/feed_logic.dart';
import '../../state/providers.dart';
import '../home/filter_sheet.dart';
import '../home/news_card.dart';
import '../widgets/common.dart';
import '../widgets/tp_glyphs.dart';
import '../widgets/tp_icon.dart';
import 'cve_bulletin.dart';
import 'hub_panels.dart';
import 'owasp.dart';

/// Alan sayfası: üstte "Tümü" ve alt başlık sekmeleri (Siber Güvenlik'te "OWASP"), sekmenin altında kısa bilgi kartı ve
/// yalnızca haberler: "Tümü"de alanın bütün haberleri, alt başlık sekmesinde yalnızca o konuyu anlatan haberler.
/// "OWASP" sekmesi OWASP Top 10 risklerini gösterir; "CVE ve Exploit" sekmesinde haberlerin üstünde güvenlik açığı
/// bülteni vardır.
class TopicHub extends ConsumerWidget {
  const TopicHub({super.key, required this.area});

  final Area area;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tp;
    final tabs = hubTabs(area);
    final tabIndex = ref.watch(navProvider.select((n) => n.hubTab)).clamp(0, tabs.length - 1);
    final tab = tabs[tabIndex];
    final filter = ref.watch(hubFilterProvider);
    final now = ref.watch(clockProvider)();
    final items = tab.owasp
        ? const <NewsItem>[]
        : hubItems(
            // Alan sayfasında son bir ayın haberleri (akış ve arşiv kartları); "1 yıl" filtresinde bir yılın kartları.
            ref.watch(filter.time == TimeFilter.year ? yearArticlesProvider : extendedArticlesProvider),
            area: area,
            subtopic: tab.subtopic,
            time: filter.time,
            sort: filter.sort,
            now: now,
          );
    final small = t.text(t.rem(0.72), color: t.c.textMuted, height: 1.6);
    // "<- Keşfet" küçük bir yazı; dokunma alanı en az 48 dp olsun diye üst satır 48 dp yüksekliğindedir. Fazladan
    // yükseklik üst boşluktan ve başlığa olan aralıktan düşülür, böylece görünüm değişmez.
    const rowHeight = kMinInteractiveDimension;
    final filterHeight = 14 + t.rem(0.375) * 2 + 2;
    final slack = (rowHeight - filterHeight) / 2;

    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
      child: CustomScrollView(
        physics: const ClampingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Container(
              padding: EdgeInsets.fromLTRB(
                t.rem(1.25),
                (t.rem(0.75) - slack).clamp(0, t.rem(0.75)),
                t.rem(1.25),
                t.rem(0.625),
              ),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: t.c.border)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: rowHeight,
                    child: Row(
                      children: [
                        Press(
                          onTap: () => ref.read(navProvider.notifier).closeHub(),
                          semanticLabel: 'Keşfet',
                          child: Container(
                            constraints: const BoxConstraints(minWidth: rowHeight, minHeight: rowHeight),
                            padding: EdgeInsets.only(right: t.rem(1)),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                TpIcon(TpGlyphs.arrowLeft, size: 14, color: t.c.textMuted),
                                SizedBox(width: t.rem(0.375)),
                                Text(
                                  'Keşfet',
                                  style: t.text(
                                    t.rem(0.75),
                                    weight: FontWeight.w500,
                                    color: t.c.textMuted,
                                    height: 1 / 0.75,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const Spacer(),
                        if (!tab.owasp)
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
                              chronological: true,
                              onApply: (f) => ref.read(hubFilterProvider.notifier).set(f),
                            ),
                          ),
                      ],
                    ),
                  ),
                  SizedBox(height: (t.rem(0.625) - slack).clamp(0, t.rem(0.625))),
                  Text(
                    area.label,
                    style: t.text(t.rem(1.125), weight: FontWeight.w700, tracking: Tp.tight, height: 1.75 / 1.125),
                  ),
                  SizedBox(height: t.rem(0.75)),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (var i = 0; i < tabs.length; i++) ...[
                          if (i > 0) SizedBox(width: t.rem(1)),
                          Press(
                            onTap: () => ref.read(navProvider.notifier).selectHubTab(i),
                            semanticLabel: tabs[i].name,
                            child: Container(
                              padding: EdgeInsets.only(bottom: t.rem(0.375)),
                              decoration: BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(color: i == tabIndex ? t.c.accent : Colors.transparent, width: 2),
                                ),
                              ),
                              child: Text(
                                tabs[i].name,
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
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(t.rem(1.25), t.rem(1), t.rem(1.25), 0),
            sliver: SliverToBoxAdapter(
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
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: EdgeInsets.only(top: t.rem(0.125)),
                          child: TpIcon(TpGlyphs.info, size: 13, color: t.c.accent),
                        ),
                        SizedBox(width: t.rem(0.5)),
                        Expanded(child: Text(tab.desc, style: small)),
                      ],
                    ),
                  ),
                  if (tab.owasp) ...[SizedBox(height: t.rem(1.25)), const OwaspPanel()],
                  if (area == Area.security && tab.subtopic == cveSubtopic) ...[
                    SizedBox(height: t.rem(1.25)),
                    const CveBulletinPanel(),
                    SizedBox(height: t.rem(1.25)),
                    const PanelTitle(title: 'Haberler ve Uyarılar'),
                  ],
                  // Sekmede yalnızca haberler listelenir: alt başlık sekmesinde yalnızca o konuyu anlatan haberler
                  // (en güncel olan üstte); konuyla ilgisi olmayan haberler buraya karışmaz.
                  if (!tab.owasp) ...[
                    if (items.isEmpty)
                      Padding(
                        padding: EdgeInsets.symmetric(vertical: t.rem(2), horizontal: t.rem(1)),
                        child: Text(
                          tab.subtopic != null
                              ? 'Bu konuda seçili kriterlere uygun haber henüz yok. Alanın bütün haberleri “Tümü” sekmesinde.'
                              : 'Seçili kriterlere uygun yeni haber bulunmuyor.',
                          textAlign: TextAlign.center,
                          style: t.text(t.rem(0.75), color: t.c.textMuted, height: 1.625),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
          if (items.isNotEmpty)
            SliverPadding(
              padding: EdgeInsets.fromLTRB(t.rem(1.25), t.rem(1), t.rem(1.25), 0),
              sliver: SliverList.separated(
                itemCount: items.length,
                separatorBuilder: (_, _) => SizedBox(height: t.rem(1)),
                itemBuilder: (context, i) => NewsCard(item: items[i], onTap: () => openNewsCard(ref, items[i])),
              ),
            ),
          const SliverToBoxAdapter(child: BottomSpacer()),
        ],
      ),
    );
  }
}
