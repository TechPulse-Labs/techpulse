import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/sheet.dart';

/// Kişisel çalışma notu (en fazla 100 kelime). [paraKey] verilirse paragrafın satır arası notudur.
/// [autoPrompt]: haber yeni kaydedildi ("Kaydedildi — Çalışma Notu Ekle", "Atla").
///
/// Haber henüz kaydedilmemişse pencereyi açmak onu kaydetmez: haber ancak "Notu Kaydet"e basılınca notuyla birlikte
/// kaydedilir. Yanlışlıkla açılan ya da vazgeçilen not hiçbir iz bırakmaz.
Future<void> showNoteSheet(
  BuildContext context, {
  required NewsItem item,
  String? paraKey,
  int? paraNumber,
  bool autoPrompt = false,
}) {
  return showTpSheet(
    context,
    builder: (_) => _NoteBody(item: item, paraKey: paraKey, paraNumber: paraNumber, autoPrompt: autoPrompt),
  );
}

class _NoteBody extends ConsumerStatefulWidget {
  const _NoteBody({required this.item, required this.paraKey, required this.paraNumber, required this.autoPrompt});

  final NewsItem item;
  final String? paraKey;
  final int? paraNumber;
  final bool autoPrompt;

  @override
  ConsumerState<_NoteBody> createState() => _NoteBodyState();
}

class _NoteBodyState extends ConsumerState<_NoteBody> {
  late final TextEditingController _controller;
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    final entry = ref.read(savedProvider.notifier).entry(widget.item.id);
    final initial = widget.paraKey != null ? (entry?.paraComments[widget.paraKey] ?? '') : (entry?.note ?? '');
    _controller = TextEditingController(text: initial)..addListener(_limit);
    _focus.addListener(() => setState(() {}));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  /// 100 kelimeyi aşan kısım atılır.
  void _limit() {
    final words = _controller.text.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.length > 100) {
      final text = words.take(100).join(' ');
      _controller.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
    setState(() {});
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final saved = ref.read(savedProvider.notifier);
    final text = _controller.text.trim();
    final wasSaved = saved.entry(widget.item.id) != null;
    if (!wasSaved && text.isEmpty) {
      // Kaydedilmemiş haberde boş not: hiçbir şey kaydedilmez.
      Navigator.of(context).pop();
      return;
    }
    if (!wasSaved) await saved.save(widget.item);
    if (widget.paraKey != null) {
      await saved.setParaComment(widget.item.id, widget.paraKey!, text);
    } else {
      await saved.setNote(widget.item.id, text);
    }
    if (!mounted) return;
    Navigator.of(context).pop();
    ref
        .read(toastProvider.notifier)
        .show(wasSaved ? 'Çalışma notu kaydedildi.' : 'Haber, çalışma notuyla birlikte kaydedilenlere eklendi.');
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final para = widget.paraKey != null;
    final title = para
        ? '${widget.paraNumber ?? 1}. Paragraf Çalışma Notu'
        : widget.autoPrompt
        ? 'Kaydedildi — Çalışma Notu Ekle'
        : 'Kişisel Çalışma Notu';
    final subtitle = para
        ? 'Satır arası çalışma notu (maks. 100 kelime)'
        : 'Yalnızca bu cihazda saklanır (maks. 100 kelime)';
    final style = t.text(t.rem(0.75), height: 1.625);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetHeader(
          title: title,
          subtitle: subtitle,
          actions: [SheetAction(widget.autoPrompt ? 'Atla' : 'Vazgeç', () => Navigator.of(context).pop())],
        ),
        SizedBox(height: t.rem(0.75)),
        Container(
          decoration: BoxDecoration(
            color: t.c.bgSubtle,
            borderRadius: BorderRadius.circular(t.rem(0.75)),
            border: Border.all(color: _focus.hasFocus ? t.c.accent : t.c.border),
          ),
          child: TextField(
            controller: _controller,
            focusNode: _focus,
            minLines: 4,
            maxLines: 4,
            style: style,
            cursorColor: t.c.accent,
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              isDense: true,
              border: InputBorder.none,
              contentPadding: EdgeInsets.all(t.rem(0.75)),
              hintText: 'Neden kaydettiğinizi veya aklınıza gelen fikri yazın...',
              hintStyle: style.copyWith(color: t.c.textMuted.withValues(alpha: 0.75)),
            ),
          ),
        ),
        SizedBox(height: t.rem(0.75)),
        Row(
          children: [
            Text('${Fmt.words(_controller.text)} / 100 kelime', style: t.mono(11, color: t.c.textMuted)),
            const Spacer(),
            Press(
              onTap: _controller.clear,
              child: Text('Notu temizle', style: t.mono(11, color: t.c.red500)),
            ),
          ],
        ),
        SizedBox(height: t.rem(0.75)),
        PrimaryButton(label: 'Notu Kaydet', verticalPadding: t.rem(0.625), onTap: _save),
      ],
    );
  }
}
