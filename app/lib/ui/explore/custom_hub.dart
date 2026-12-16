import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/article_opener.dart';
import '../../state/custom_areas.dart';
import '../../state/feed_logic.dart';
import '../../state/providers.dart';
import '../home/filter_sheet.dart';
import '../home/news_card.dart';
import '../widgets/common.dart';
import '../widgets/tp_glyphs.dart';
import '../widgets/tp_icon.dart';

/// Kendi alanının sayfası (Keşfet → Kendi alanlarınız): alanın terimlerinin geçtiği haberler ve yazılar, en yeni en
/// üstte. Sabit alanların sayfasıyla aynı düzen; alt başlık sekmeleri yerine alanı kaldırma bağlantısı vardır.
class CustomTopicHub extends ConsumerWidget {
  const CustomTopicHub({super.key, required this.area});

  final CustomArea area;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tp;
    final filter = ref.watch(hubFilterProvider);
    final now = ref.watch(clockProvider)();
    final matches = ref.watch(customMatchesProvider);
    final source = ref.watch(filter.time == TimeFilter.year ? yearArticlesProvider : extendedArticlesProvider);
    final value = matches.value;
    final items = value == null
        ? const <NewsItem>[]
        : sortItems(
            value.itemsOf(area, source.where((n) => filter.time.accepts(n.publishedAt, now))),
            chronological(filter.sort),
            now,
          );
    final loading = value == null && matches.isLoading;
    final small = t.text(t.rem(0.72), color: t.c.textMuted, height: 1.6);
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
                t.rem(0.875),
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
                  Row(
                    children: [
                      TpIcon(TpGlyphs.hash, size: t.rem(1.125), color: t.c.accent, strokeWidth: 2.2),
                      SizedBox(width: t.rem(0.375)),
                      Expanded(
                        child: Text(
                          area.label,
                          style: t.text(
                            t.rem(1.125),
                            weight: FontWeight.w700,
                            tracking: Tp.tight,
                            height: 1.75 / 1.125,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Text('Kendi alanınız', style: t.mono(10.5, color: t.c.textMuted, height: 1.5)),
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
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '“${area.label}” konusunu anlatan haberler ve yazılar, en yeni en üstte olacak şekilde '
                                'sıralanır. Bu alan yalnızca bu telefonda saklanır.',
                                style: small,
                              ),
                              SizedBox(height: t.rem(0.375)),
                              Press(
                                onTap: () {
                                  ref.read(customAreasProvider.notifier).remove(area.id);
                                  ref.read(navProvider.notifier).closeHub();
                                  ref.read(toastProvider.notifier).show('“${area.label}” alanlarınızdan kaldırıldı.');
                                },
                                semanticLabel: '${area.label} alanını kaldır',
                                child: Padding(
                                  padding: EdgeInsets.symmetric(vertical: t.rem(0.25)),
                                  child: Text(
                                    'Alanı kaldır',
                                    style: t.mono(11, weight: FontWeight.w600, color: t.c.accent, height: 1.5),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (items.isEmpty)
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: t.rem(2), horizontal: t.rem(1)),
                      child: Text(
                        loading
                            ? 'Haberler aranıyor…'
                            : 'Şu an “${area.label}” ile ilgili seçili kriterlere uygun haber yok. Yeni haberler '
                                  'geldikçe burada ve “Sizin İçin” akışında görünecek.',
                        textAlign: TextAlign.center,
                        style: t.text(t.rem(0.75), color: t.c.textMuted, height: 1.625),
                      ),
                    ),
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
