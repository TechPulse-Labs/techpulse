import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../widgets/common.dart';

/// Akıştaki görselli haber kartı.
class NewsCard extends StatelessWidget {
  const NewsCard({super.key, required this.item, required this.onTap});

  final NewsItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final meta = t.mono(t.rem(0.68), color: t.c.textMuted);
    return Press(
      onTap: onTap,
      pressedOpacity: 0.9,
      semanticLabel: item.title,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: t.c.bgCard,
          borderRadius: BorderRadius.circular(t.rem(1)),
          border: Border.all(color: t.c.border),
          boxShadow: const [BoxShadow(color: Color(0x0D000000), blurRadius: 2, offset: Offset(0, 1))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: t.rem(9),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(color: t.c.neutral900),
                  NewsImage(url: item.imageUrl, area: item.area),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [Color(0x99000000), Color(0x00000000), Color(0x33000000)],
                      ),
                    ),
                  ),
                  if (item.area != null)
                    Positioned(
                      top: t.rem(0.75),
                      left: t.rem(0.75),
                      child: AreaBadge(item.area!, style: BadgeStyle.card),
                    ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.all(t.rem(1)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(item.title, style: t.serif(t.rem(1.05), height: 1.28)),
                  SizedBox(height: t.rem(0.5)),
                  Text(
                    item.desc,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: t.text(t.rem(0.75), color: t.c.textMuted, height: 1.625),
                  ),
                  SizedBox(height: t.rem(0.5)),
                  Container(
                    padding: EdgeInsets.only(top: t.rem(0.375)),
                    decoration: BoxDecoration(
                      border: Border(top: BorderSide(color: t.c.border)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${item.sourceName} • ${Fmt.ago(item.publishedAt)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: meta,
                          ),
                        ),
                        SizedBox(width: t.rem(0.5)),
                        Text('${item.minutes} dk okuma', style: meta),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
