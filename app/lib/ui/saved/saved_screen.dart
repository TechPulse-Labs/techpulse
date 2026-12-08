import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../state/feed_logic.dart';
import '../../state/providers.dart';
import '../home/filter_sheet.dart';
import '../widgets/common.dart';
import '../widgets/tp_glyphs.dart';
import 'note_sheet.dart';

/// Kaydedilenler: sola kaydırarak silme, başlık ve notlarda arama, alan/zaman/sıralama filtresi.
class SavedScreen extends ConsumerStatefulWidget {
  const SavedScreen({super.key});

  @override
  ConsumerState<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends ConsumerState<SavedScreen> {
  final _search = TextEditingController();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  List<SavedEntry> _filtered(List<SavedEntry> all, FeedFilter filter, DateTime now) {
    final q = Fmt.lower(_search.text.trim());
    final list = all.where((e) {
      final areaMatch = filter.areas.isEmpty || filter.areas.contains(e.item.area);
      final timeMatch = filter.time.accepts(e.savedAt, now);
      final para = e.paraComments.values.join(' ');
      final queryMatch =
          q.isEmpty ||
          Fmt.lower(e.item.title).contains(q) ||
          Fmt.lower(e.note).contains(q) ||
          Fmt.lower(para).contains(q) ||
          Fmt.lower(e.item.area?.label ?? '').contains(q);
      return areaMatch && timeMatch && queryMatch;
    }).toList();
    switch (filter.sort) {
      case SortOrder.recommended:
      case SortOrder.newest:
        list.sort((a, b) => b.savedAt.compareTo(a.savedAt));
      case SortOrder.oldest:
        list.sort((a, b) => a.savedAt.compareTo(b.savedAt));
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final filter = ref.watch(savedFilterProvider);
    final now = ref.watch(clockProvider)();
    final entries = _filtered(ref.watch(savedListProvider), filter, now);
    listenTabTop(ref, AppTab.saved, _scroll);

    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
      child: CustomScrollView(
        controller: _scroll,
        physics: const ClampingScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          PinnedHeaderSliver(
            child: Container(
              padding: EdgeInsets.fromLTRB(t.rem(1.25), t.rem(0.75), t.rem(1.25), t.rem(0.75)),
              decoration: BoxDecoration(
                color: t.c.bgApp,
                border: Border(bottom: BorderSide(color: t.c.border)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Kaydedilen',
                              style: t.text(
                                t.rem(1.125),
                                weight: FontWeight.w700,
                                tracking: Tp.tight,
                                height: 1.75 / 1.125,
                              ),
                            ),
                            Text(
                              'Silmek için sola kaydırın • Başlık veya not içinde arayın',
                              style: t.text(11, color: t.c.textMuted),
                            ),
                          ],
                        ),
                      ),
                      IconBoxButton(
                        glyph: TpGlyphs.sliders,
                        iconSize: 15,
                        padding: t.rem(0.5),
                        radius: t.rem(0.75),
                        dot: filter.active,
                        tooltip: 'Filtrele',
                        onTap: () => showFilterSheet(
                          context,
                          title: 'Filtrele',
                          initial: filter,
                          withAreas: true,
                          onApply: (f) => ref.read(savedFilterProvider.notifier).set(f),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: t.rem(0.625)),
                  TpSearchField(
                    controller: _search,
                    hint: 'Başlık veya kişisel notlarda ara...',
                    iconSize: t.rem(0.875),
                    leftPadding: t.rem(2),
                    onChanged: (_) => setState(() {}),
                  ),
                ],
              ),
            ),
          ),
          if (entries.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: t.rem(2.5), horizontal: t.rem(1.25)),
                child: Text(
                  'Arama veya filtreye uygun kaydedilmiş içerik bulunamadı.',
                  textAlign: TextAlign.center,
                  style: t.text(t.rem(0.75), color: t.c.textMuted, height: 1 / 0.75),
                ),
              ),
            )
          else
            SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: t.rem(1.25)),
              sliver: SliverList.builder(
                itemCount: entries.length,
                itemBuilder: (context, i) => _SwipeRow(
                  key: ValueKey(entries[i].id),
                  entry: entries[i],
                  first: i == 0,
                  onDelete: () => ref.read(savedProvider.notifier).remove(entries[i].id),
                  onOpen: () => ref.read(navProvider.notifier).openDetail(entries[i].item),
                  onNote: () => showNoteSheet(context, item: entries[i].item),
                ),
              ),
            ),
          const SliverToBoxAdapter(child: BottomSpacer()),
        ],
      ),
    );
  }
}

class _SwipeRow extends StatefulWidget {
  const _SwipeRow({
    super.key,
    required this.entry,
    required this.first,
    required this.onDelete,
    required this.onOpen,
    required this.onNote,
  });

  final SavedEntry entry;
  final bool first;
  final VoidCallback onDelete;
  final VoidCallback onOpen;
  final VoidCallback onNote;

  @override
  State<_SwipeRow> createState() => _SwipeRowState();
}

class _SwipeRowState extends State<_SwipeRow> {
  bool _open = false;
  double _dx = 0;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final e = widget.entry;
    final hasNote = e.note.isNotEmpty;
    final card = Container(
      color: t.c.bgApp,
      padding: EdgeInsets.symmetric(vertical: t.rem(0.875)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Press(
            onTap: widget.onOpen,
            pressedOpacity: 0.85,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: t.rem(0.375),
                  runSpacing: t.rem(0.25),
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (e.item.area != null) AreaBadge(e.item.area!),
                    Text('• ${Fmt.savedAgo(e.savedAt)}', style: t.mono(10, color: t.c.textMuted)),
                    if (e.paraComments.isNotEmpty)
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: t.rem(0.375), vertical: t.rem(0.125)),
                        decoration: BoxDecoration(
                          color: t.c.accentSoft,
                          borderRadius: BorderRadius.circular(t.rem(0.25)),
                        ),
                        child: Text(
                          '${e.paraComments.length} paragraf notu',
                          style: t.mono(10, weight: FontWeight.w600, color: t.c.accent),
                        ),
                      ),
                  ],
                ),
                SizedBox(height: t.rem(0.25)),
                Text(e.item.title, style: t.text(t.rem(0.75), weight: FontWeight.w700, height: 1.375)),
              ],
            ),
          ),
          SizedBox(height: t.rem(0.5)),
          Press(
            onTap: widget.onNote,
            pressedOpacity: 0.85,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: t.rem(0.625), vertical: t.rem(0.375)),
              decoration: BoxDecoration(
                color: t.c.bgSubtle,
                borderRadius: BorderRadius.circular(t.rem(0.5)),
                border: Border.all(color: t.c.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      hasNote ? e.note : '+ Kişisel not ekle (maks. 100 kelime)...',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: t.text(11, color: hasNote ? t.c.textMain : t.c.textMuted),
                    ),
                  ),
                  SizedBox(width: t.rem(0.5)),
                  Text(hasNote ? 'Düzenle' : 'Ekle', style: t.mono(10, color: t.c.accent)),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    return Container(
      decoration: BoxDecoration(
        border: widget.first ? null : Border(top: BorderSide(color: t.c.border)),
      ),
      child: ClipRect(
        child: Stack(
          children: [
            Positioned(
              top: 0,
              bottom: 0,
              right: 0,
              width: t.rem(5),
              child: Press(
                onTap: widget.onDelete,
                semanticLabel: 'Sil',
                child: Container(
                  color: t.c.danger,
                  alignment: Alignment.center,
                  child: Text(
                    'Sil',
                    style: t.text(t.rem(0.75), weight: FontWeight.w600, color: Colors.white, height: 1 / 0.75),
                  ),
                ),
              ),
            ),
            GestureDetector(
              onHorizontalDragStart: (_) => _dx = 0,
              onHorizontalDragUpdate: (d) => _dx += d.delta.dx,
              onHorizontalDragEnd: (_) {
                if (_dx < -40) {
                  setState(() => _open = true);
                } else if (_dx > 20) {
                  setState(() => _open = false);
                }
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                transform: Matrix4.translationValues(_open ? -t.rem(5) : 0, 0, 0),
                child: card,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
