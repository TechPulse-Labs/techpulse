import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/glossary.dart';
import '../../core/links.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/feed_logic.dart';
import '../../state/providers.dart';
import '../home/news_card.dart';
import '../saved/note_sheet.dart';
import '../widgets/common.dart';
import '../widgets/tp_glyphs.dart';
import '../widgets/tp_icon.dart';
import 'rich_paragraph.dart';
import 'share_sheet.dart';
import 'term_sheet.dart';

/// Haber detayı: Temel/Teknik okuma modu, çerçeveli "Özet" ve hemen altında "Olayın Arka Planı", başlıklı bölümler,
/// kavram kartları, satır arası notlar, kişisel çalışma notu, kaynağa bağlantı ve en altta benzer haberler.
class DetailScreen extends ConsumerStatefulWidget {
  const DetailScreen({super.key, required this.item});

  final NewsItem item;

  @override
  ConsumerState<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends ConsumerState<DetailScreen> {
  final _scroll = ScrollController();
  final _progress = ValueNotifier<double>(0);

  /// Haber metninin bittiği nokta: ilerleme çubuğu benzer haberleri değil, yalnızca haberin kendisini ölçer.
  final _endKey = GlobalKey();

  /// Notu açık (görünür) paragraflar.
  final Set<String> _expanded = {};

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_updateProgress);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _updateProgress();
      // Okuma geçmişi (son 20 haber).
      ref.read(historyProvider.notifier).add(item);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _progress.dispose();
    super.dispose();
  }

  /// Okuma ilerlemesi: kaydırma konumunun, haber metninin sonunun ekranın altına geldiği konuma oranı. Metnin tamamı
  /// tek seferde yerleştirildiği için uzunluk kaydırırken değişmez; çubuk titremez ve konumu doğru gösterir.
  void _updateProgress() {
    if (!_scroll.hasClients) return;
    final position = _scroll.position;
    var end = position.maxScrollExtent;
    final target = _endKey.currentContext?.findRenderObject();
    if (target != null && target.attached) {
      final viewport = RenderAbstractViewport.maybeOf(target);
      if (viewport != null) end = viewport.getOffsetToReveal(target, 1).offset;
    }
    end = end.clamp(0.0, position.maxScrollExtent);
    final value = end <= 0 ? 1.0 : (position.pixels / end).clamp(0.0, 1.0);
    if ((value - _progress.value).abs() > 0.0005 || value == 0 || value == 1) _progress.value = value;
  }

  NewsItem get item => widget.item;

  Future<void> _toggleSave(SavedEntry? entry) async {
    final saved = ref.read(savedProvider.notifier);
    final toast = ref.read(toastProvider.notifier);
    if (entry != null) {
      await saved.remove(item.id);
      toast.show('Haber kaydedilenlerden çıkarıldı.');
      return;
    }
    await saved.save(item);
    toast.show('Haber kaydedilenlere eklendi.');
    if (!mounted) return;
    await showNoteSheet(context, item: item, autoPrompt: true);
  }

  Future<void> _paragraphTap(SavedEntry? entry, String key, int number) async {
    final has = entry?.paraComments[key]?.isNotEmpty ?? false;
    if (has) {
      setState(() => _expanded.contains(key) ? _expanded.remove(key) : _expanded.add(key));
      return;
    }
    await _openParagraphNote(key, number);
  }

  /// Paragraf notu: haber burada kaydedilmez; "Notu Kaydet"e basılınca notla birlikte kaydedilir.
  Future<void> _openParagraphNote(String key, int number) async {
    await showNoteSheet(context, item: item, paraKey: key, paraNumber: number);
    if (!mounted) return;
    final saved = ref.read(savedProvider.notifier).entry(item.id);
    if (saved?.paraComments[key]?.isNotEmpty ?? false) setState(() => _expanded.add(key));
  }

  Future<void> _openSource() async {
    ref.read(toastProvider.notifier).show('Orijinal kaynak açılıyor (${item.sourceName}).');
    final uri = webUri(item.url);
    if (uri == null) {
      ref.read(toastProvider.notifier).show('Bağlantı açılamadı.');
      return;
    }
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      ref.read(toastProvider.notifier).show('Bağlantı açılamadı.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final entry = ref.watch(savedListProvider).where((e) => e.id == item.id).firstOrNull;
    final showOriginal = ref.watch(settingsProvider.select((s) => s.showOriginalTitle));
    final content = item.content;
    var mode = ref.watch(readingModeProvider);
    if (mode == ReadingMode.technical && content?.technical == null) mode = ReadingMode.simple;
    final text = mode == ReadingMode.technical ? content!.technical! : content?.simple;
    final meta = [item.area?.label, item.sourceName].whereType<String>().join(' • ');
    final related = relatedItems(item, ref.watch(articlesProvider), ref.watch(clockProvider)());

    // Not açılıp kapanınca ya da yazı boyutu değişince metnin sonu yer değiştirir.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _updateProgress();
    });

    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (_) {
        _updateProgress();
        return false;
      },
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
        child: CustomScrollView(
          controller: _scroll,
          physics: const ClampingScrollPhysics(),
          slivers: [
            PinnedHeaderSliver(
              child: _Header(
                saved: entry != null,
                onBack: () => ref.read(navProvider.notifier).closeDetail(),
                onShare: () => showShareSheet(context, item),
                onSave: () => _toggleSave(entry),
                progress: _progress,
              ),
            ),
            // Haberin tamamı tek parça yerleştirilir (tembel liste değil): uzunluk baştan bellidir.
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(t.rem(1.25), t.rem(1), t.rem(1.25), 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(t.rem(1)),
                      child: SizedBox(
                        height: t.rem(11),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            ColoredBox(color: t.c.neutral900),
                            NewsImage(url: item.imageUrl, area: item.area),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(height: t.rem(1)),
                    Row(
                      children: [
                        Expanded(
                          child: Text(meta, style: t.mono(10, color: t.c.textMuted)),
                        ),
                        SizedBox(width: t.rem(0.5)),
                        _ModeToggle(
                          mode: mode,
                          technicalAvailable: content?.technical != null,
                          onChanged: (m) => ref.read(readingModeProvider.notifier).set(m),
                        ),
                      ],
                    ),
                    SizedBox(height: t.rem(1)),
                    Text(item.title, style: t.serif(t.rem(1.4), height: 1.25)),
                    if (showOriginal && item.titleOriginal.isNotEmpty && item.titleOriginal != item.title) ...[
                      SizedBox(height: t.rem(0.375)),
                      Text(item.titleOriginal, style: t.mono(11, color: t.c.textMuted, italic: true, height: 1.375)),
                    ],
                    SizedBox(height: t.rem(1.25)),
                    if (text != null)
                      _Body(
                        text: text,
                        mode: mode,
                        terms: content!.terms,
                        background: content.background,
                        entry: entry,
                        expanded: _expanded,
                        onTerm: (key) {
                          final term = content.terms[key];
                          if (term != null) showTermSheet(context, term);
                        },
                        onTrigger: (key, number) => _paragraphTap(entry, key, number),
                        onEditComment: (key, number) => _openParagraphNote(key, number),
                      )
                    else
                      Text(
                        item.desc,
                        textAlign: TextAlign.justify,
                        style: t.text(t.rem(0.9375), color: t.c.textBody, height: 1.8),
                      ),
                    if (entry != null && entry.note.isNotEmpty) ...[
                      SizedBox(height: t.rem(1.25)),
                      _MainNote(
                        note: entry.note,
                        onTap: () => showNoteSheet(context, item: item),
                      ),
                    ],
                    SizedBox(height: t.rem(1.25)),
                    if (item.url.isNotEmpty)
                      Press(
                        onTap: _openSource,
                        pressedOpacity: 0.9,
                        child: Container(
                          padding: EdgeInsets.symmetric(vertical: t.rem(0.625)),
                          decoration: BoxDecoration(
                            color: t.c.accent,
                            borderRadius: BorderRadius.circular(t.rem(0.75)),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'Orijinal haberi kaynağından incele →',
                            style: t.text(
                              t.rem(0.75),
                              weight: FontWeight.w600,
                              color: t.c.accentContrast,
                              height: 1 / 0.75,
                            ),
                          ),
                        ),
                      ),
                    SizedBox(key: _endKey, height: t.rem(0.25)),
                  ],
                ),
              ),
            ),
            if (related.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(t.rem(1.25), t.rem(1.75), t.rem(1.25), 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(height: 1, color: t.c.border),
                      SizedBox(height: t.rem(1.25)),
                      Text('Benzer Haberler', style: t.serif(t.rem(1.2), height: 1.3)),
                      SizedBox(height: t.rem(0.25)),
                      Text(
                        'Bu konuyu farklı açılardan ele alan ve aynı alandan güncel haberler',
                        style: t.text(t.rem(0.75), color: t.c.textMuted, height: 1.5),
                      ),
                      for (final other in related) ...[
                        SizedBox(height: t.rem(1)),
                        NewsCard(item: other, onTap: () => ref.read(navProvider.notifier).openDetail(other)),
                      ],
                    ],
                  ),
                ),
              ),
            const SliverToBoxAdapter(child: BottomSpacer()),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.saved,
    required this.onBack,
    required this.onShare,
    required this.onSave,
    required this.progress,
  });

  final bool saved;
  final VoidCallback onBack;
  final VoidCallback onShare;
  final VoidCallback onSave;
  final ValueNotifier<double> progress;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    return Container(
      decoration: BoxDecoration(
        color: t.c.bgApp,
        border: Border(bottom: BorderSide(color: t.c.border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(t.rem(1.25), t.rem(0.75), t.rem(1.25), t.rem(0.625)),
            child: Row(
              children: [
                Press(
                  onTap: onBack,
                  semanticLabel: 'Geri',
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: t.rem(0.25)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TpIcon(TpGlyphs.arrowLeft, size: 14, color: t.c.textMuted),
                        SizedBox(width: t.rem(0.375)),
                        Text(
                          'Geri',
                          style: t.text(t.rem(0.75), weight: FontWeight.w500, color: t.c.textMuted, height: 1 / 0.75),
                        ),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                Press(
                  onTap: onShare,
                  semanticLabel: 'Paylaş',
                  child: Container(
                    padding: EdgeInsets.all(t.rem(0.375)),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(t.rem(0.5)),
                      border: Border.all(color: t.c.border),
                    ),
                    child: TpIcon(TpGlyphs.share, size: 13, color: t.c.textMain),
                  ),
                ),
                SizedBox(width: t.rem(0.5)),
                Press(
                  onTap: onSave,
                  semanticLabel: saved ? 'Kaydedildi' : 'Kaydet',
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: t.rem(0.625), vertical: t.rem(0.375)),
                    decoration: BoxDecoration(
                      color: saved ? t.c.accentSoft : null,
                      borderRadius: BorderRadius.circular(t.rem(0.5)),
                      border: Border.all(color: saved ? t.c.accent : t.c.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TpIcon(TpGlyphs.bookmark, size: 13, color: saved ? t.c.accent : t.c.textMain, filled: saved),
                        SizedBox(width: t.rem(0.375)),
                        Text(
                          saved ? 'Kaydedildi' : 'Kaydet',
                          style: t.text(11, weight: FontWeight.w500, color: saved ? t.c.accent : t.c.textMain),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Canlı okuma ilerleme çubuğu
          SizedBox(
            height: 3,
            child: ValueListenableBuilder<double>(
              valueListenable: progress,
              builder: (context, value, _) => CustomPaint(
                size: Size.infinite,
                painter: ReadingProgressPainter(value: value, track: t.c.bgSubtle, fill: t.c.accent),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Okuma ilerleme çubuğu tek bir boyamayla çizilir (yerleşim yeniden hesaplanmaz).
class ReadingProgressPainter extends CustomPainter {
  const ReadingProgressPainter({required this.value, required this.track, required this.fill});

  /// 0 (başlangıç) ile 1 (haberin sonu) arası.
  final double value;
  final Color track;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = track);
    if (value > 0) canvas.drawRect(Rect.fromLTWH(0, 0, size.width * value, size.height), Paint()..color = fill);
  }

  @override
  bool shouldRepaint(ReadingProgressPainter old) => old.value != value || old.track != track || old.fill != fill;
}

class _ModeToggle extends StatelessWidget {
  const _ModeToggle({required this.mode, required this.technicalAvailable, required this.onChanged});

  final ReadingMode mode;
  final bool technicalAvailable;
  final ValueChanged<ReadingMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    Widget button(ReadingMode value, String label, {bool enabled = true}) {
      final selected = mode == value;
      return Opacity(
        opacity: enabled ? 1 : 0.4,
        child: Press(
          onTap: enabled ? () => onChanged(value) : null,
          semanticLabel: label,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: t.rem(0.625), vertical: t.rem(0.25)),
            decoration: BoxDecoration(
              color: selected ? t.c.accent : null,
              borderRadius: BorderRadius.circular(t.rem(0.375)),
            ),
            child: Text(
              label,
              style: t.text(
                11,
                weight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected ? t.c.accentContrast : t.c.textMuted,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: EdgeInsets.all(t.rem(0.125)),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(t.rem(0.5)),
        border: Border.all(color: t.c.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          button(ReadingMode.simple, 'Temel'),
          button(ReadingMode.technical, 'Teknik', enabled: technicalAvailable),
        ],
      ),
    );
  }
}

/// Okuma metni. Sıra: çerçeveli "Özet", hemen altında çerçeveli "Olayın Arka Planı", ardından başlıklı bölümler.
/// Bölüm başlıkları paragraftan büyük (serif), paragraflar iki yana yaslı ve geniş satır aralıklı; her paragrafın
/// sonunda satır arası not düğmesi, not açıksa paragrafın altında not kutusu.
class _Body extends StatelessWidget {
  const _Body({
    required this.text,
    required this.mode,
    required this.terms,
    required this.background,
    required this.entry,
    required this.expanded,
    required this.onTerm,
    required this.onTrigger,
    required this.onEditComment,
  });

  final ModeText text;
  final ReadingMode mode;
  final Map<String, Term> terms;
  final String background;
  final SavedEntry? entry;
  final Set<String> expanded;
  final ValueChanged<String> onTerm;
  final void Function(String key, int number) onTrigger;
  final void Function(String key, int number) onEditComment;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final body = t.text(t.rem(0.9375), color: t.c.textBody, height: 1.8);
    final heading = t.serif(t.rem(1.175), color: t.c.textMain, height: 1.3);
    var index = 0;
    // Temel kavramlar haberde yalnızca ilk geçtikleri yerde işaretlenir; editörün açıkladıkları tekrar işaretlenmez.
    final glossary = GlossaryScope(excluded: Glossary.excludedBy(terms.entries.map((e) => (e.key, e.value.title))));
    void openGlossary(GlossaryEntry e) =>
        showTermSheet(context, Term(tag: e.tag, title: e.title, desc: e.desc, example: e.example, tr: e.tr));

    List<Widget> paragraph(String text, {TextStyle? style}) {
      final key = SavedEntry.paraKey(mode, index);
      final number = index + 1;
      index++;
      final comment = entry?.paraComments[key];
      final hasComment = comment != null && comment.isNotEmpty;
      return [
        RichParagraph(
          text: text,
          style: style ?? body,
          terms: terms,
          onTerm: onTerm,
          glossary: glossary,
          onGlossary: openGlossary,
          trailing: CommentTrigger(hasComment: hasComment, onTap: () => onTrigger(key, number)),
        ),
        if (hasComment && expanded.contains(key)) ...[
          SizedBox(height: t.rem(0.5)),
          CommentBox(text: comment, onTap: () => onEditComment(key, number)),
        ],
      ];
    }

    final children = <Widget>[];
    if (text.overview.isNotEmpty) {
      children.add(
        _Frame(
          label: 'Özet',
          emphasized: true,
          children: paragraph(text.overview, style: body.copyWith(color: t.c.textMain)),
        ),
      );
    }
    if (background.isNotEmpty) {
      if (children.isNotEmpty) children.add(SizedBox(height: t.rem(0.875)));
      children.add(
        _Frame(
          label: 'Olayın Arka Planı',
          children: [
            RichParagraph(
              text: background,
              style: t.text(t.rem(0.875), color: t.c.textBody, height: 1.75),
              terms: const {},
              onTerm: (_) {},
              glossary: glossary,
              onGlossary: openGlossary,
            ),
          ],
        ),
      );
    }
    for (final section in text.sections) {
      if (section.heading.isNotEmpty) {
        children.add(SizedBox(height: t.rem(1.75)));
        children.add(Text(section.heading, style: heading));
        children.add(SizedBox(height: t.rem(0.625)));
      } else {
        children.add(SizedBox(height: t.rem(1)));
      }
      for (var i = 0; i < section.paragraphs.length; i++) {
        if (i > 0) children.add(SizedBox(height: t.rem(1)));
        children.addAll(paragraph(section.paragraphs[i]));
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  }
}

/// Temaya uygun çerçeve: "Özet" vurgulu (yumuşak vurgu zemini, vurgu çizgisi), "Olayın Arka Planı" kart zemini.
class _Frame extends StatelessWidget {
  const _Frame({required this.label, required this.children, this.emphasized = false});

  final String label;
  final List<Widget> children;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    return Container(
      padding: EdgeInsets.fromLTRB(t.rem(1), t.rem(0.875), t.rem(1), t.rem(1)),
      decoration: BoxDecoration(
        color: emphasized ? t.c.accentSoft : t.c.bgCard,
        borderRadius: BorderRadius.circular(t.rem(1)),
        border: Border.all(color: emphasized ? t.c.accentBorder : t.c.border),
      ),
      child: Column(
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
              MonoLabel(label, color: t.c.accent, weight: FontWeight.w700, size: 10.5),
            ],
          ),
          SizedBox(height: t.rem(0.625)),
          ...children,
        ],
      ),
    );
  }
}

class _MainNote extends StatelessWidget {
  const _MainNote({required this.note, required this.onTap});

  final String note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    return Press(
      onTap: onTap,
      pressedOpacity: 0.95,
      child: Container(
        padding: EdgeInsets.all(t.rem(0.875)),
        decoration: BoxDecoration(
          color: t.c.accentSoft,
          borderRadius: BorderRadius.circular(t.rem(1)),
          border: Border.all(color: t.c.accent),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: MonoLabel('Kişisel Çalışma Notun', color: t.c.accent, weight: FontWeight.w600),
                ),
                MonoLabel('Düzenle ›', color: t.c.accent, weight: FontWeight.w600),
              ],
            ),
            SizedBox(height: t.rem(0.25)),
            Text(note, style: t.text(11.5, height: 1.625)),
          ],
        ),
      ),
    );
  }
}
