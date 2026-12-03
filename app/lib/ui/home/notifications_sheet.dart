import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/sheet.dart';

/// Seçili alanlardaki bildirimler (alan seçilmemişse hepsi).
List<AppNotification> visibleNotifications(WidgetRef ref) {
  final interests = ref.watch(settingsProvider.select((s) => s.interests));
  final all = ref.watch(notificationsProvider);
  return interests.isEmpty ? all : all.where((n) => interests.contains(n.area)).toList();
}

Future<void> showNotificationsSheet(BuildContext context) =>
    showTpSheet(context, maxHeightFactor: 0.8, builder: (_) => const _NotificationsBody());

class _NotificationsBody extends ConsumerWidget {
  const _NotificationsBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tp;
    final list = visibleNotifications(ref);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetHeader(
          title: 'Bildirimler',
          subtitle: 'En fazla 50 kayıt tutulur • Dokunarak okundu yapın',
          subtitleSize: 10.5,
          actions: [
            SheetAction(
              'Okunanları sil',
              () => ref.read(notificationsProvider.notifier).clearRead(),
              color: t.c.accent,
              size: 11,
            ),
            SheetAction('Kapat', () => Navigator.of(context).pop()),
          ],
        ),
        SizedBox(height: t.rem(0.75)),
        if (list.isEmpty)
          Padding(
            padding: EdgeInsets.symmetric(vertical: t.rem(2)),
            child: Text(
              'Seçili alanlarınızda yeni bildirim bulunmuyor.',
              textAlign: TextAlign.center,
              style: t.text(t.rem(0.75), color: t.c.textMuted, height: 1 / 0.75),
            ),
          )
        else
          for (var i = 0; i < list.length; i++)
            _NotificationRow(
              notification: list[i],
              first: i == 0,
              onTap: () {
                final n = list[i];
                ref.read(notificationsProvider.notifier).markRead(n.id);
                Navigator.of(context).pop();
                final item = ref.read(articlesProvider).where((a) => a.id == n.id).firstOrNull;
                if (item != null) ref.read(navProvider.notifier).openDetail(item);
              },
            ),
      ],
    );
  }
}

class _NotificationRow extends StatelessWidget {
  const _NotificationRow({required this.notification, required this.first, required this.onTap});

  final AppNotification notification;
  final bool first;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final n = notification;
    return Press(
      onTap: onTap,
      pressedOpacity: 0.85,
      child: Container(
        padding: EdgeInsets.symmetric(vertical: t.rem(0.75)),
        decoration: BoxDecoration(
          border: first ? null : Border(top: BorderSide(color: t.c.border)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              margin: EdgeInsets.only(top: t.rem(0.375)),
              width: t.rem(0.5),
              height: t.rem(0.5),
              decoration: BoxDecoration(color: n.unread ? t.c.accent : Colors.transparent, shape: BoxShape.circle),
            ),
            SizedBox(width: t.rem(0.625)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      AreaBadge(n.area),
                      const Spacer(),
                      Text(Fmt.ago(n.publishedAt), style: t.mono(10, color: t.c.textMuted)),
                    ],
                  ),
                  SizedBox(height: t.rem(0.25)),
                  Text(
                    n.title,
                    style: t.text(
                      t.rem(0.75),
                      weight: n.unread ? FontWeight.w700 : FontWeight.w400,
                      color: n.unread ? t.c.textMain : t.c.textMuted,
                      height: 1.375,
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
