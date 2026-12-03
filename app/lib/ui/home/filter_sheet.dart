import 'package:flutter/material.dart';

import '../../core/areas.dart';
import '../../core/theme.dart';
import '../../state/feed_logic.dart';
import '../../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/sheet.dart';

/// Zaman ve sıralama filtresi ("Akış Filtresi", "Bölüm Filtresi"); kaydedilenlerde alan seçimi de vardır ("Filtrele").
/// Seçimler "Uygula" ile geçerli olur; "Sıfırla" varsayılana hemen döner.
Future<void> showFilterSheet(
  BuildContext context, {
  required String title,
  required FeedFilter initial,
  required ValueChanged<FeedFilter> onApply,
  bool withAreas = false,
}) {
  return showTpSheet(
    context,
    maxHeightFactor: withAreas ? 0.85 : null,
    builder: (_) => _FilterBody(title: title, initial: initial, onApply: onApply, withAreas: withAreas),
  );
}

class _FilterBody extends StatefulWidget {
  const _FilterBody({required this.title, required this.initial, required this.onApply, required this.withAreas});

  final String title;
  final FeedFilter initial;
  final ValueChanged<FeedFilter> onApply;
  final bool withAreas;

  @override
  State<_FilterBody> createState() => _FilterBodyState();
}

class _FilterBodyState extends State<_FilterBody> {
  late TimeFilter _time = widget.initial.time;
  late SortOrder _sort = widget.initial.sort;
  late Set<Area> _areas = {...widget.initial.areas};

  FeedFilter get _draft => FeedFilter(time: _time, sort: _sort, areas: widget.withAreas ? _areas : const {});

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final gap = SizedBox(height: t.rem(1));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetHeader(
          title: widget.title,
          actions: [
            SheetAction('Sıfırla', () {
              setState(() {
                _time = TimeFilter.all;
                _sort = SortOrder.recommended;
                _areas = {};
              });
              widget.onApply(const FeedFilter());
            }, color: t.c.accent),
            SheetAction('Kapat', () => Navigator.of(context).pop()),
          ],
        ),
        if (widget.withAreas) ...[
          gap,
          const MonoLabel('Alan'),
          SizedBox(height: t.rem(0.5)),
          Wrap(
            spacing: t.rem(0.375),
            runSpacing: t.rem(0.375),
            children: [
              for (final area in Area.topicOrder)
                ChoiceButton(
                  label: area.label,
                  selected: _areas.contains(area),
                  onTap: () => setState(() => _areas.contains(area) ? _areas.remove(area) : _areas.add(area)),
                ),
            ],
          ),
        ],
        gap,
        const MonoLabel('Zaman'),
        SizedBox(height: t.rem(0.5)),
        Wrap(
          spacing: t.rem(0.375),
          runSpacing: t.rem(0.375),
          children: [
            for (final f in TimeFilter.values)
              ChoiceButton(label: f.label, selected: _time == f, onTap: () => setState(() => _time = f)),
          ],
        ),
        gap,
        const MonoLabel('Sıralama'),
        SizedBox(height: t.rem(0.5)),
        Row(
          children: [
            for (var i = 0; i < SortOrder.values.length; i++) ...[
              if (i > 0) SizedBox(width: t.rem(0.375)),
              Expanded(
                child: ChoiceButton(
                  label: SortOrder.values[i].label,
                  selected: _sort == SortOrder.values[i],
                  expand: true,
                  padding: EdgeInsets.symmetric(vertical: t.rem(0.5), horizontal: t.rem(0.25)),
                  onTap: () => setState(() => _sort = SortOrder.values[i]),
                ),
              ),
            ],
          ],
        ),
        gap,
        PrimaryButton(
          label: 'Uygula',
          onTap: () {
            widget.onApply(_draft);
            Navigator.of(context).pop();
          },
        ),
      ],
    );
  }
}
