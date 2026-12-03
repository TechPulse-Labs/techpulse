import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../saved/note_sheet.dart';
import '../widgets/common.dart';
import '../widgets/tp_glyphs.dart';
import '../widgets/tp_icon.dart';
import 'rich_paragraph.dart';
import 'term_sheet.dart';

/// Haber detayı: Temel/Teknik okuma modu, "Özet" ve ayrıntılar, kavram kartları, satır arası notlar,
/// kişisel çalışma notu, olayın arka planı ve kaynağa bağlantı.
class DetailScreen extends ConsumerStatefulWidget {
  const DetailScreen({super.key, required this.item});

  final NewsItem item;

  @override
  ConsumerState<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends ConsumerState<DetailScreen> {
  final _scroll = ScrollController();
  final _progress = ValueNotifier<double>(0);

  /// Notu açık (görünür) paragraflar.
  final Set<String> _expanded = {};

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_updateProgress);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateProgress());
  }

  @override
  void dispose() {
    _scroll.dispose();
    _progress.dispose();
    super.dispose();
  }

  void _updateProgress() {
    if (!_scroll.hasClients) return;
    final max = _scroll.position.maxScrollExtent;
    _progress.value = max <= 0 ? 1 : (_scroll.offset / max).clamp(0, 1);
  }

  NewsItem get item => widget.item;

  Future<void> _toggleSave(SavedEntry? entry) async {
    final saved = ref.read(savedProvider.notifier);
    if (entry != null) {
      await saved.remove(item.id);
      return;
    }
    final created = await saved.save(item);
    if (!mounted) return;
    await showNoteSheet(context, entryId: created.id, autoPrompt: true);
  }

  Future<void> _paragraphTap(SavedEntry? entry, String key, int number) async {
    final has = entry?.paraComments[key]?.isNotEmpty ?? false;
    if (has) {
      setState(() => _expanded.contains(key) ? _expanded.remove(key) : _expanded.add(key));
      return;
    }
    await _openParagraphNote(key, number);
  }

  Future<void> _openParagraphNote(String key, int number) async {
    final created = await ref.read(savedProvider.notifier).save(item);
    setState(() => _expanded.add(key));
    if (!mounted) return;
    await showNoteSheet(context, entryId: created.id, paraKey: key, paraNumber: number);
  }

  void _share() {
    Clipboard.setData(ClipboardData(text: '${item.title} — ${item.desc} (TechPulse)'));
    ref.read(toastProvider.notifier).show('Haber özeti paylaşım için panoya kopyalandı.');
  }

  Future<void> _openSource() async {
    ref.read(toastProvider.notifier).show('Orijinal kaynak bağlantısı hazırlanıyor (${item.sourceName}).');
    final uri = Uri.tryParse(item.url);
    if (uri == null || !uri.hasScheme) return;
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
    final minutes = text?.minutes ?? 1;
    // Satır yalnızca • işaretlerinde kırılsın ("2 dk" ile "okuma" ayrı satıra düşmesin).
    final meta = [
      item.area?.label,
      item.sourceName,
      '$minutes dk okuma',
    ].whereType<String>().map((s) => s.replaceAll(' ', '\u00A0')).join(' • ');

    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
      child: CustomScrollView(
        controller: _scroll,
        physics: const ClampingScrollPhysics(),
        slivers: [
          PinnedHeaderSliver(
            child: _Header(
              saved: entry != null,
              onBack: () => ref.read(navProvider.notifier).closeDetail(),
              onShare: _share,
              onSave: () => _toggleSave(entry),
              progress: _progress,
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(t.rem(1.25), t.rem(1), t.rem(1.25), 0),
            sliver: SliverList.list(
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
                Text(item.title, style: t.serif(t.rem(1.35), height: 1.25)),
                if (showOriginal && item.titleOriginal.isNotEmpty && item.titleOriginal != item.title) ...[
                  SizedBox(height: t.rem(0.375)),
                  Text(item.titleOriginal, style: t.mono(11, color: t.c.textMuted, italic: true, height: 1.375)),
                ],
                SizedBox(height: t.rem(1)),
                if (text != null)
                  _Body(
                    text: text,
                    mode: mode,
                    terms: content!.terms,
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
                  Text(item.desc, style: t.text(t.rem(0.875), color: t.c.textMuted, height: 1.625)),
                if (entry != null && entry.note.isNotEmpty) ...[
                  SizedBox(height: t.rem(1)),
                  _MainNote(
                    note: entry.note,
                    onTap: () => showNoteSheet(context, entryId: entry.id),
                  ),
                ],
                if ((content?.background ?? '').isNotEmpty) ...[
                  SizedBox(height: t.rem(1)),
                  Container(
                    padding: EdgeInsets.all(t.rem(0.875)),
                    decoration: BoxDecoration(
                      color: t.c.bgCard,
                      borderRadius: BorderRadius.circular(t.rem(1)),
                      border: Border.all(color: t.c.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        MonoLabel('Olayın Arka Planı', color: t.c.accent, weight: FontWeight.w600),
                        SizedBox(height: t.rem(0.375)),
                        Text(content!.background, style: t.text(11.5, color: t.c.textMuted, height: 1.625)),
                      ],
                    ),
                  ),
                ],
                SizedBox(height: t.rem(1)),
                if (item.url.isNotEmpty)
                  Press(
                    onTap: _openSource,
                    pressedOpacity: 0.9,
                    child: Container(
                      padding: EdgeInsets.symmetric(vertical: t.rem(0.625)),
                      decoration: BoxDecoration(color: t.c.accent, borderRadius: BorderRadius.circular(t.rem(0.75))),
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
                const BottomSpacer(),
              ],
            ),
          ),
        ],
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
          Container(
            height: 3,
            color: t.c.bgSubtle,
            alignment: Alignment.centerLeft,
            child: ValueListenableBuilder<double>(
              valueListenable: progress,
              builder: (context, value, _) => FractionallySizedBox(
                widthFactor: value,
                heightFactor: 1,
                child: ColoredBox(color: t.c.accent),
              ),
            ),
          ),
        ],
      ),
    );
  }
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

/// Okuma metni: "Özet" başlığı ve özet paragrafı, ardından ayrıntı bölümleri. Her paragrafın sonunda satır arası
/// not düğmesi; not açıksa paragrafın altında gösterilir.
class _Body extends StatelessWidget {
  const _Body({
    required this.text,
    required this.mode,
    required this.terms,
    required this.entry,
    required this.expanded,
    required this.onTerm,
    required this.onTrigger,
    required this.onEditComment,
  });

  final ModeText text;
  final ReadingMode mode;
  final Map<String, Term> terms;
  final SavedEntry? entry;
  final Set<String> expanded;
  final ValueChanged<String> onTerm;
  final void Function(String key, int number) onTrigger;
  final void Function(String key, int number) onEditComment;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final body = t.text(t.rem(0.875), color: t.c.textMuted, height: 1.625);
    final heading = t.text(t.rem(0.9375), weight: FontWeight.w700, color: t.c.textMain, height: 1.375);
    final children = <Widget>[];
    var index = 0;

    void addHeading(String title, {required bool first}) {
      if (!first) children.add(SizedBox(height: t.rem(0.25)));
      children.add(Text(title, style: heading));
      children.add(SizedBox(height: t.rem(0.375)));
    }

    void addParagraph(String paragraph) {
      final key = SavedEntry.paraKey(mode, index);
      final number = index + 1;
      final comment = entry?.paraComments[key];
      final hasComment = comment != null && comment.isNotEmpty;
      children.add(
        RichParagraph(
          text: paragraph,
          style: body,
          terms: terms,
          onTerm: onTerm,
          trailing: CommentTrigger(hasComment: hasComment, onTap: () => onTrigger(key, number)),
        ),
      );
      if (hasComment && expanded.contains(key)) {
        children.add(SizedBox(height: t.rem(0.375)));
        children.add(CommentBox(text: comment, onTap: () => onEditComment(key, number)));
      }
      children.add(SizedBox(height: t.rem(0.75)));
      index++;
    }

    if (text.overview.isNotEmpty) {
      addHeading('Özet', first: true);
      addParagraph(text.overview);
    }
    for (final section in text.sections) {
      if (section.heading.isNotEmpty) addHeading(section.heading, first: children.isEmpty);
      for (final p in section.paragraphs) {
        addParagraph(p);
      }
    }
    if (children.isNotEmpty) children.removeLast();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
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
