import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../state/article_opener.dart';
import '../../state/feed_logic.dart';
import '../../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/tp_glyphs.dart';
import '../widgets/tp_icon.dart';
import 'filter_sheet.dart';
import 'news_card.dart';
import 'notifications_sheet.dart';

/// Ana akış: yapışkan üst çubuk, aşağı çekip yenileme, selam, "Sizin İçin / Tümü" ve haber kartları.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> with SingleTickerProviderStateMixin {
  static const _threshold = 58.0;

  final _scroll = ScrollController();
  late final AnimationController _spin = AnimationController(vsync: this, duration: const Duration(seconds: 1));

  /// Aşağı çekme miktarı. Yalnızca gösterge yeniden çizilir (bütün akış değil): çekerken titreme olmaz.
  final _pull = ValueNotifier<double>(0);
  bool _pulling = false;
  bool _dragging = false;
  bool _refreshing = false;
  double _startY = 0;

  @override
  void dispose() {
    _scroll.dispose();
    _spin.dispose();
    _pull.dispose();
    super.dispose();
  }

  double get _offset => _scroll.hasClients ? _scroll.offset : 0;

  Future<void> _refresh(String doneLabel) async {
    if (_refreshing) return;
    _pull.value = 0;
    setState(() => _refreshing = true);
    unawaited(_spin.repeat());
    final started = DateTime.now();
    final error = await refreshFeeds(ref);
    final elapsed = DateTime.now().difference(started);
    if (elapsed < const Duration(milliseconds: 520)) {
      await Future<void>.delayed(const Duration(milliseconds: 520) - elapsed);
    }
    if (!mounted) return;
    _spin.stop();
    setState(() => _refreshing = false);
    ref.read(toastProvider.notifier).show(error == null ? doneLabel : 'Akış güncellenemedi: ${error.message}');
  }

  void _logoTap() {
    if (_scroll.hasClients) _scroll.animateTo(0, duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
    _refresh('En üste dönüldü ve akış güncellendi.');
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    // Alt menüdeki "Akış"a dokunulunca en üste kay (zaten Akış'taysa logodaki gibi yenile).
    ref.listen(homeTopProvider, (previous, next) {
      if (next.refresh) {
        _logoTap();
      } else if (_scroll.hasClients) {
        _scroll.animateTo(0, duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
      }
    });
    final settings = ref.watch(settingsProvider);
    final tab = ref.watch(homeTabProvider);
    final filter = ref.watch(homeFilterProvider);
    final news = ref.watch(newsProvider);
    final now = ref.watch(clockProvider)();
    // "Sizin İçin": seçili alanlar ve kendi alanları (ör. "Node.js"); kendi alanlarının haberleri ayrı isolate'ta bulunur.
    final customAreas = ref.watch(customAreasProvider);
    final customMatches = customAreas.isEmpty ? null : ref.watch(customMatchesProvider).value;
    // "1 ay" filtresinde 30 günlük, "1 yıl" filtresinde bir yıllık arşiv kartları da listelenir.
    final items = homeFeed(
      ref.watch(switch (filter.time) {
        TimeFilter.month => extendedArticlesProvider,
        TimeFilter.year => yearArticlesProvider,
        _ => articlesProvider,
      }),
      tab: tab,
      interests: settings.interests,
      time: filter.time,
      sort: filter.sort,
      now: now,
      custom: customMatches == null || customAreas.isEmpty
          ? null
          : (n) => customAreas.any((a) => customMatches.matches(a, n)),
    );
    final unread = visibleNotifications(ref).any((n) => n.unread);

    final greeting = settings.name.isEmpty ? Fmt.greeting(now) : '${Fmt.greeting(now)}, ${settings.name}';
    final subtitle = tab == HomeTab.all
        ? 'Tüm alanlarda ${items.length} güncel gelişme listeleniyor'
        : settings.interests.isNotEmpty || customAreas.isNotEmpty
        ? 'Seçili alanlarınızda ${items.length} güncel gelişme var'
        : 'Henüz ilgi alanı seçilmedi';

    Widget feed;
    if (news.value == null && news.isLoading) {
      feed = const _FeedMessage('Akış yükleniyor...');
    } else if (news.value == null && news.hasError) {
      feed = const _FeedMessage('Akış yüklenemedi. İnternet bağlantınızı kontrol edip aşağı çekerek yenileyin.');
    } else if (items.isEmpty) {
      feed = _FeedMessage(
        tab == HomeTab.forYou && settings.interests.isEmpty && customAreas.isEmpty
            ? 'Henüz ilgi alanı seçmediniz. Ayarlar’dan alan seçebilir veya Tümü sekmesine geçebilirsiniz.'
            : 'Seçili kriterlere uygun yeni içerik bulunmuyor.',
      );
    } else {
      feed = const SizedBox.shrink();
    }

    return Listener(
      onPointerDown: (e) {
        if (_offset <= 0 && !_refreshing) {
          _startY = e.position.dy;
          _pulling = true;
          if (_dragging) setState(() => _dragging = false);
        }
      },
      onPointerMove: (e) {
        if (!_pulling) return;
        final delta = e.position.dy - _startY;
        if (delta > 0 && _offset <= 0) {
          if (!_dragging) setState(() => _dragging = true);
          _pull.value = math.min(82, delta * 0.55);
        } else if (delta < 0) {
          _pulling = false;
          _pull.value = 0;
        }
      },
      onPointerUp: (_) {
        if (!_pulling) return;
        _pulling = false;
        setState(() => _dragging = false);
        if (_pull.value >= _threshold) {
          _refresh('Akış güncellendi.');
        } else {
          _pull.value = 0;
        }
      },
      onPointerCancel: (_) {
        _pulling = false;
        _pull.value = 0;
        setState(() => _dragging = false);
      },
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
        child: CustomScrollView(
          controller: _scroll,
          physics: const ClampingScrollPhysics(),
          slivers: [
            PinnedHeaderSliver(
              child: Container(
                padding: EdgeInsets.fromLTRB(t.rem(1.25), t.rem(1), t.rem(1.25), t.rem(0.75)),
                decoration: BoxDecoration(
                  color: t.c.bgApp,
                  border: Border(bottom: BorderSide(color: t.c.border)),
                ),
                child: Row(
                  children: [
                    Press(
                      onTap: _logoTap,
                      semanticLabel: 'En üste dön ve yenile',
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const PulseMark(),
                          SizedBox(width: t.rem(0.625)),
                          const Wordmark(size: 16),
                        ],
                      ),
                    ),
                    const Spacer(),
                    IconBoxButton(
                      glyph: TpGlyphs.sliders,
                      iconSize: 15,
                      padding: t.rem(0.5),
                      radius: t.rem(0.75),
                      dot: filter.active,
                      tooltip: 'Filtrele',
                      onTap: () => showFilterSheet(
                        context,
                        title: 'Akış Filtresi',
                        initial: filter,
                        chronological: tab == HomeTab.all,
                        onApply: (f) => ref.read(homeFilterProvider.notifier).set(f),
                      ),
                    ),
                    SizedBox(width: t.rem(0.375)),
                    IconBoxButton(
                      glyph: TpGlyphs.bellRound,
                      iconSize: 15,
                      padding: t.rem(0.5),
                      radius: t.rem(0.75),
                      dot: unread,
                      tooltip: 'Bildirimler',
                      onTap: () => showNotificationsSheet(context),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: ValueListenableBuilder<double>(
                valueListenable: _pull,
                builder: (context, pull, _) {
                  final indicatorHeight = _refreshing ? 38.0 : pull;
                  final indicatorOpacity = _refreshing ? 1.0 : math.min(1.0, pull / _threshold);
                  final indicatorText = _refreshing
                      ? 'Akış güncelleniyor...'
                      : pull >= _threshold
                      ? 'Yenilemek için bırakın'
                      : 'Yenilemek için aşağı çekin';
                  return AnimatedContainer(
                    duration: _dragging ? Duration.zero : const Duration(milliseconds: 200),
                    height: indicatorHeight,
                    alignment: Alignment.center,
                    child: Opacity(
                      opacity: indicatorOpacity,
                      child: indicatorHeight < 12
                          ? null
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                RotationTransition(
                                  turns: _spin,
                                  child: TpIcon(
                                    TpGlyphs.spinner,
                                    size: t.rem(0.875),
                                    color: t.c.accent,
                                    strokeWidth: 2.2,
                                  ),
                                ),
                                SizedBox(width: t.rem(0.5)),
                                Text(indicatorText, style: t.mono(11, color: t.c.accent)),
                              ],
                            ),
                    ),
                  );
                },
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(t.rem(1.25), t.rem(0.875), t.rem(1.25), t.rem(0.25)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      greeting,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.text(16, weight: FontWeight.w700, height: 1.375, tracking: Tp.tight),
                    ),
                    SizedBox(height: t.rem(0.125)),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.mono(11, color: t.c.textMuted),
                    ),
                    SizedBox(height: t.rem(0.625)),
                    _FeedTabs(tab: tab, onChanged: (v) => ref.read(homeTabProvider.notifier).set(v)),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(t.rem(1.25), t.rem(0.75), t.rem(1.25), 0),
              sliver: items.isEmpty
                  ? SliverToBoxAdapter(child: feed)
                  : SliverList.separated(
                      itemCount: items.length,
                      separatorBuilder: (_, _) => SizedBox(height: t.rem(1)),
                      itemBuilder: (context, i) => NewsCard(item: items[i], onTap: () => openNewsCard(ref, items[i])),
                    ),
            ),
            const SliverToBoxAdapter(child: BottomSpacer()),
          ],
        ),
      ),
    );
  }
}

class _FeedTabs extends StatelessWidget {
  const _FeedTabs({required this.tab, required this.onChanged});

  final HomeTab tab;
  final ValueChanged<HomeTab> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    Widget button(HomeTab value, String label) {
      final selected = tab == value;
      return Expanded(
        child: Press(
          onTap: () => onChanged(value),
          pressedOpacity: 0.85,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: EdgeInsets.symmetric(vertical: t.rem(0.375)),
            decoration: BoxDecoration(
              color: selected ? t.c.accent : null,
              borderRadius: BorderRadius.circular(t.rem(0.5)),
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              style: t.text(
                t.rem(0.75),
                weight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected ? t.c.accentContrast : t.c.textMuted,
                height: 1 / 0.75,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: EdgeInsets.all(t.rem(0.25)),
      decoration: BoxDecoration(
        color: t.c.bgSubtle,
        borderRadius: BorderRadius.circular(t.rem(0.75)),
        border: Border.all(color: t.c.border),
      ),
      child: Row(
        children: [
          button(HomeTab.forYou, 'Sizin İçin'),
          SizedBox(width: t.rem(0.375)),
          button(HomeTab.all, 'Tümü'),
        ],
      ),
    );
  }
}

class _FeedMessage extends StatelessWidget {
  const _FeedMessage(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: t.rem(3), horizontal: t.rem(1)),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: t.text(t.rem(0.75), color: t.c.textMuted, height: 1.625),
      ),
    );
  }
}
