import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/areas.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../state/custom_areas.dart';
import '../state/providers.dart';
import '../state/topic_match.dart';
import 'widgets/common.dart';
import 'widgets/sheet.dart';
import 'widgets/tp_glyphs.dart';
import 'widgets/tp_icon.dart';

/// "+ Kendi alanını ekle" penceresi. LinkedIn'de yetenek eklerken olduğu gibi kullanıcı yazmadan önce önerileri
/// kaydırarak görür: önce seçtiği alanlara yakın öneriler, sonra şu an gündemde olan konular, sonra gruplar
/// (programlama dilleri, yapay zekâ, veritabanları …). Her önerinin yanında son bir ayda kaç haberin o konuyu
/// anlattığı yazar; öneriler grup içinde haberi çok olandan aza sıralanır. Yazınca öneriler süzülür ve yazılan
/// kelimenin kendisi de eklenebilir ("“NoSQL” ekle · 3 haber").
///
/// [selected]: şu anki kendi alanları (ekranın taslağı); [areas]: seçili sabit alanlar (öneriler buna göre öne çıkar).
/// Dönüş: yeni kendi alanları listesi; "Vazgeç" ile kapanırsa null.
Future<List<CustomArea>?> showTopicPicker(
  BuildContext context, {
  required List<CustomArea> selected,
  required Set<Area> areas,
}) => showTpSheet<List<CustomArea>>(
  context,
  maxHeightFactor: 0.9,
  expandable: true,
  builder: (_) => TopicPicker(selected: selected, areas: areas),
);

class TopicPicker extends ConsumerStatefulWidget {
  const TopicPicker({super.key, required this.selected, required this.areas});

  final List<CustomArea> selected;
  final Set<Area> areas;

  @override
  ConsumerState<TopicPicker> createState() => _TopicPickerState();
}

class _TopicPickerState extends ConsumerState<TopicPicker> {
  late final List<CustomArea> _selected = [...widget.selected];
  final _query = TextEditingController();
  Map<String, int>? _counts;
  int? _typedCount;
  String _typedFor = '';
  Timer? _debounce;
  late final List<String> _trending;

  @override
  void initState() {
    super.initState();
    final items = ref.read(extendedArticlesProvider);
    _trending = trendingTags(items, ref.read(clockProvider)());
    final candidates = [
      for (final s in kTopicSuggestions) CustomArea.fromSuggestion(s),
      for (final tag in _trending) CustomArea.typed(tag),
    ];
    unawaited(
      countTopics(items, candidates).then((counts) {
        if (mounted) setState(() => _counts = counts);
      }),
    );
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  bool _isSelected(String id) => _selected.any((a) => a.id == id);

  void _toggle(CustomArea area) {
    setState(() {
      if (_isSelected(area.id)) {
        _selected.removeWhere((a) => a.id == area.id);
      } else if (_selected.length >= kMaxCustomAreas) {
        ref.read(toastProvider.notifier).show('En fazla $kMaxCustomAreas kendi alanı ekleyebilirsiniz.');
      } else {
        _selected.add(area);
      }
    });
  }

  void _addTyped() {
    final text = cleanTopicLabel(_query.text);
    if (text.isEmpty) return;
    final area = CustomArea.typed(text);
    if (!_isSelected(area.id)) _toggle(area);
    _query.clear();
    setState(() {
      _typedCount = null;
      _typedFor = '';
    });
  }

  /// Yazılan kelimenin haber sayısı: yazma durduktan sonra (ayrı isolate'ta) hesaplanır.
  void _onChanged(String value) {
    setState(() {});
    _debounce?.cancel();
    final text = cleanTopicLabel(value);
    if (text.isEmpty) return;
    _debounce = Timer(const Duration(milliseconds: 250), () async {
      final area = CustomArea.typed(text);
      final counts = await countTopics(ref.read(extendedArticlesProvider), [area]);
      if (!mounted || cleanTopicLabel(_query.text) != text) return;
      setState(() {
        _typedFor = text;
        _typedCount = counts[area.id] ?? 0;
      });
    });
  }

  int? _count(String id) => _counts?[id];

  /// Grup içinde haberi çok olan öne; sayılar gelmeden önce katalog sırası.
  List<TopicSuggestion> _sorted(Iterable<TopicSuggestion> list) {
    final items = list.toList();
    if (_counts == null) return items;
    final order = {for (var i = 0; i < items.length; i++) items[i].label: i};
    items.sort((a, b) {
      final byCount = (_count(topicId(b.label)) ?? 0).compareTo(_count(topicId(a.label)) ?? 0);
      return byCount != 0 ? byCount : order[a.label]!.compareTo(order[b.label]!);
    });
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final side = t.rem(1.25);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final query = cleanTopicLabel(_query.text);
    final h = t.text(t.rem(0.625), weight: FontWeight.w700, tracking: Tp.wider, color: t.c.textMuted, height: 1.6);

    Widget section(String title, List<Widget> chips, {String? caption}) => Padding(
      padding: EdgeInsets.only(bottom: t.rem(1.125)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(Fmt.upper(title), style: h),
          if (caption != null) Text(caption, style: t.text(10.5, color: t.c.textMuted, height: 1.5)),
          SizedBox(height: t.rem(0.5)),
          Wrap(spacing: t.rem(0.375), runSpacing: t.rem(0.375), children: chips),
        ],
      ),
    );

    Widget chip(CustomArea area) => TopicChip(
      label: area.label,
      count: _count(area.id),
      selected: _isSelected(area.id),
      onTap: () => _toggle(area),
    );

    final children = <Widget>[];
    if (_selected.isNotEmpty) {
      children.add(
        section('Eklediğiniz alanlar', [
          for (final area in _selected) CustomAreaChip(label: area.label, onRemove: () => _toggle(area)),
        ]),
      );
    }
    if (query.isEmpty) {
      final personal = _sorted(
        kTopicSuggestions.where((s) => s.area != null && widget.areas.contains(s.area)),
      ).take(12);
      if (widget.areas.isNotEmpty && personal.isNotEmpty) {
        children.add(
          section('Seçtiğiniz alanlara göre', [for (final s in personal) chip(CustomArea.fromSuggestion(s))]),
        );
      }
      if (_trending.isNotEmpty) {
        children.add(
          section('Şu an gündemde', [
            for (final tag in _trending) chip(CustomArea.typed(tag)),
          ], caption: 'Son bir haftanın haberlerinde en çok geçen konular'),
        );
      }
      for (final group in kTopicGroups) {
        children.add(
          section(group, [
            for (final s in _sorted(kTopicSuggestions.where((s) => s.group == group)))
              chip(CustomArea.fromSuggestion(s)),
          ]),
        );
      }
    } else {
      final typed = CustomArea.typed(query);
      final known = suggestionFor(query) != null;
      final matches = _sorted(searchSuggestions(query)).take(30).toList();
      final count = _typedFor == query ? _typedCount : null;
      children.add(
        Padding(
          padding: EdgeInsets.only(bottom: t.rem(1)),
          child: _TypedRow(
            label: typed.label,
            known: known,
            selected: _isSelected(typed.id),
            count: count,
            onTap: _isSelected(typed.id) ? () => _toggle(typed) : _addTyped,
          ),
        ),
      );
      if (matches.isNotEmpty) {
        children.add(
          section('Öneriler', [
            for (final s in matches)
              if (topicId(s.label) != typed.id) chip(CustomArea.fromSuggestion(s)),
          ]),
        );
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetDragArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(side, t.rem(0.5), side, t.rem(0.75)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: t.rem(2.25),
                    height: t.rem(0.25),
                    decoration: BoxDecoration(color: t.c.border, borderRadius: BorderRadius.circular(t.rem(0.125))),
                  ),
                ),
                SizedBox(height: t.rem(0.5)),
                SheetHeader(
                  title: 'Kendi alanını ekle',
                  subtitle: 'Bir teknoloji, konu ya da şirket yazın veya önerilerden seçin',
                  subtitleSize: 10.5,
                  actions: [SheetAction('Vazgeç', () => Navigator.of(context).pop())],
                ),
                SizedBox(height: t.rem(0.75)),
                TpSearchField(
                  controller: _query,
                  hint: 'Örn. Node.js, NoSQL, Kubernetes',
                  iconSize: t.rem(1),
                  leftPadding: t.rem(2.25),
                  onChanged: _onChanged,
                  onSubmitted: (_) => _addTyped(),
                  submitAction: TextInputAction.done,
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: ListView(
            primary: true,
            physics: const AlwaysScrollableScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.fromLTRB(side, t.rem(0.25), side, side),
            children: children,
          ),
        ),
        Container(
          padding: EdgeInsets.fromLTRB(side, t.rem(0.625), side, t.rem(0.75) + bottomInset),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: t.c.border)),
          ),
          child: PrimaryButton(
            label: _selected.isEmpty ? 'Tamam' : 'Tamam · ${_selected.length} alan',
            onTap: () => Navigator.of(context).pop(_selected),
          ),
        ),
      ],
    );
  }
}

/// Yazılan kelimeyi ekleme satırı: "+ “NoSQL” ekle" ve haber sayısı.
class _TypedRow extends StatelessWidget {
  const _TypedRow({
    required this.label,
    required this.known,
    required this.selected,
    required this.count,
    required this.onTap,
  });

  final String label;
  final bool known;
  final bool selected;
  final int? count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final note = count == null
        ? 'Haberler aranıyor…'
        : count == 0
        ? 'Şu an haber yok; yeni haberler geldikçe alanınızda görünür.'
        : 'Son bir ayda $count haber';
    return Press(
      onTap: onTap,
      semanticLabel: selected ? '$label eklendi' : '$label ekle',
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: t.rem(0.75), vertical: t.rem(0.625)),
        decoration: BoxDecoration(
          color: selected ? t.c.accentSoft : t.c.bgSubtle,
          borderRadius: BorderRadius.circular(t.rem(0.75)),
          border: Border.all(color: selected ? t.c.accent : t.c.border),
        ),
        child: Row(
          children: [
            TpIcon(selected ? TpGlyphs.check : TpGlyphs.plus, size: t.rem(1), color: t.c.accent, strokeWidth: 2),
            SizedBox(width: t.rem(0.625)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    selected ? '“$label” eklendi' : '“$label” ekle',
                    style: t.text(t.rem(0.75), weight: FontWeight.w700, height: 1.4),
                  ),
                  Text(note, style: t.text(10.5, color: t.c.textMuted, height: 1.5)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Öneri çipi: ad ve haber sayısı; seçiliyken vurgu renginde ve tik işaretli.
class TopicChip extends StatelessWidget {
  const TopicChip({super.key, required this.label, required this.selected, required this.onTap, this.count});

  final String label;
  final bool selected;
  final int? count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final color = selected ? t.c.accentContrast : t.c.textMain;
    final muted = selected ? t.c.accentContrast.withValues(alpha: 0.75) : t.c.textMuted;
    return Press(
      onTap: onTap,
      pressedOpacity: 0.85,
      semanticLabel: count == null ? label : '$label, $count haber',
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: t.rem(0.625), vertical: t.rem(0.3125)),
        decoration: BoxDecoration(
          color: selected ? t.c.accent : null,
          borderRadius: BorderRadius.circular(t.rem(0.75)),
          border: Border.all(color: selected ? t.c.accent : t.c.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (selected) ...[
              TpIcon(TpGlyphs.check, size: 11, color: color, strokeWidth: 2.4),
              SizedBox(width: t.rem(0.25)),
            ],
            Text(
              label,
              style: t.text(11, weight: selected ? FontWeight.w600 : FontWeight.w500, color: color, height: 1.5),
            ),
            if (count != null && count! > 0) ...[
              SizedBox(width: t.rem(0.375)),
              Text('$count', style: t.mono(9.5, color: muted, height: 1.5)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Eklenmiş kendi alanı: vurgu renginde, "×" ile kaldırılır.
class CustomAreaChip extends StatelessWidget {
  const CustomAreaChip({super.key, required this.label, required this.onRemove, this.fontSize = 11});

  final String label;
  final VoidCallback onRemove;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    return Press(
      onTap: onRemove,
      pressedOpacity: 0.85,
      semanticLabel: '$label alanını kaldır',
      child: Container(
        padding: EdgeInsets.fromLTRB(t.rem(0.625), t.rem(0.3125), t.rem(0.5), t.rem(0.3125)),
        decoration: BoxDecoration(
          color: t.c.accent,
          borderRadius: BorderRadius.circular(t.rem(0.75)),
          border: Border.all(color: t.c.accent),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TpIcon(TpGlyphs.hash, size: fontSize, color: t.c.accentContrast, strokeWidth: 2.2),
            SizedBox(width: t.rem(0.25)),
            Text(
              label,
              style: t.text(fontSize, weight: FontWeight.w600, color: t.c.accentContrast, height: 1.5),
            ),
            SizedBox(width: t.rem(0.375)),
            TpIcon(TpGlyphs.x, size: fontSize, color: t.c.accentContrast, strokeWidth: 2.2),
          ],
        ),
      ),
    );
  }
}

/// "+ Kendi alanını ekle" düğmesi (kesik çizgili çerçeve).
class AddTopicChip extends StatelessWidget {
  const AddTopicChip({super.key, required this.onTap, this.fontSize = 11});

  final VoidCallback onTap;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    return Press(
      onTap: onTap,
      semanticLabel: 'Kendi alanını ekle',
      child: CustomPaint(
        painter: DashedBorderPainter(color: t.c.accent, radius: t.rem(0.75)),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: t.rem(0.625), vertical: t.rem(0.3125)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TpIcon(TpGlyphs.plus, size: fontSize + 1, color: t.c.accent, strokeWidth: 2.4),
              SizedBox(width: t.rem(0.25)),
              Text(
                'Kendi alanını ekle',
                style: t.text(fontSize, weight: FontWeight.w600, color: t.c.accent, height: 1.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kesik çizgili yuvarlak köşeli çerçeve ("+ Kendi alanını ekle").
class DashedBorderPainter extends CustomPainter {
  const DashedBorderPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)).deflate(0.6));
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(metric.extractPath(distance, distance + 4), paint);
        distance += 7;
      }
    }
  }

  @override
  bool shouldRepaint(DashedBorderPainter oldDelegate) => oldDelegate.color != color || oldDelegate.radius != radius;
}

/// Yazılan metne uyan öneriler: önce adı yazılanla başlayanlar, sonra adında ya da yazılışlarında geçenler.
List<TopicSuggestion> searchSuggestions(String query) {
  final q = topicId(query);
  if (q.isEmpty) return const [];
  final starts = <TopicSuggestion>[];
  final contains = <TopicSuggestion>[];
  for (final s in kTopicSuggestions) {
    final label = topicId(s.label);
    if (label.startsWith(q) || label.split(RegExp(r'[\s/().-]+')).any((w) => w.startsWith(q))) {
      starts.add(s);
    } else if (label.contains(q) || s.terms.any((term) => topicId(term.replaceFirst('!', '')).startsWith(q))) {
      contains.add(s);
    }
  }
  return [...starts, ...contains];
}

/// "Şu an gündemde": son yedi günün haberlerinde en çok geçen konu etiketleri (en az iki haberde). Hazır önerilerle,
/// sabit alanların ve sekmelerin adlarıyla aynı olanlar gösterilmez.
List<String> trendingTags(List<NewsItem> items, DateTime now, {int limit = 10}) {
  final excluded = <String>{
    for (final s in kTopicSuggestions) ...[
      topicId(s.label),
      for (final term in s.terms) topicId(term.replaceFirst('!', '')),
    ],
    for (final a in Area.values) ...[topicId(a.label), for (final s in a.subtopics) topicId(s.name)],
  };
  final counts = <String, int>{};
  final shown = <String, Map<String, int>>{};
  for (final item in items) {
    if (now.difference(item.publishedAt).inDays >= 7) continue;
    final topics = item.raw['topics'];
    if (topics is! List) continue;
    for (final raw in topics.whereType<String>()) {
      final label = cleanTopicLabel(raw);
      final id = topicId(label);
      if (id.length < 2 || excluded.contains(id)) continue;
      counts[id] = (counts[id] ?? 0) + 1;
      final forms = shown.putIfAbsent(id, () => {});
      forms[label] = (forms[label] ?? 0) + 1;
    }
  }
  final ids = counts.keys.where((id) => counts[id]! >= 2).toList()
    ..sort((a, b) {
      final byCount = counts[b]!.compareTo(counts[a]!);
      return byCount != 0 ? byCount : a.compareTo(b);
    });
  return [
    for (final id in ids.take(limit))
      (shown[id]!.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key,
  ];
}
