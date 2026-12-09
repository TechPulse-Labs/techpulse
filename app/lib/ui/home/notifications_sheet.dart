import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../state/article_opener.dart';
import '../../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/sheet.dart';
import '../widgets/tp_glyphs.dart';
import '../widgets/tp_icon.dart';

/// Seçili alanlardaki bildirimler (alan seçilmemişse hepsi), seçilen sırayla.
List<AppNotification> visibleNotifications(WidgetRef ref) {
  final interests = ref.watch(settingsProvider.select((s) => s.interests));
  final newestFirst = ref.watch(notificationOrderProvider);
  final all = ref.watch(notificationsProvider);
  final list = interests.isEmpty ? [...all] : all.where((n) => interests.contains(n.area)).toList();
  list.sort((a, b) => newestFirst ? b.publishedAt.compareTo(a.publishedAt) : a.publishedAt.compareTo(b.publishedAt));
  return list;
}

/// Ekranın %80'i yüksekliğinde açılır; yukarı çekilince tam sayfa olur, aşağı çekilince kapanır.
Future<void> showNotificationsSheet(BuildContext context) =>
    showTpSheet(context, maxHeightFactor: 0.8, expandable: true, builder: (_) => const _NotificationsBody());

/// Bildirimler kısa güncel özetlerdir: satıra dokunmak okundu yapar; haberi açmak için sağdaki ok kullanılır (haber
/// açılınca da okundu sayılır). Başlık (tutamak, "Bildirimler", açıklama, "Kapat") sabittir; sıralama ve "Hepsi
/// okundu / Okunanları sil" satırları bildirimlerle birlikte kayar.
class _NotificationsBody extends ConsumerWidget {
  const _NotificationsBody();

  Future<void> _open(BuildContext context, WidgetRef ref, AppNotification n) async {
    ref.read(notificationsProvider.notifier).markRead(n.id);
    final navigator = Navigator.of(context);
    final toast = ref.read(toastProvider.notifier);
    final opened = await openArticleById(ref, n.id);
    if (opened) {
      navigator.pop();
    } else {
      toast.show('Bu haber artık arşivde bulunmuyor.');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tp;
    final list = visibleNotifications(ref);
    final newestFirst = ref.watch(notificationOrderProvider);
    final anyUnread = list.any((n) => n.unread);
    final side = t.rem(1.25);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Sabit başlık: liste kayarken yerinde kalır; buradan çekince de pencere büyür ya da kapanır.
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
                  title: 'Bildirimler',
                  subtitle: 'En fazla 50 kayıt • Dokununca okundu sayılır, ok ile haber açılır',
                  subtitleSize: 10.5,
                  actions: [SheetAction('Kapat', () => Navigator.of(context).pop())],
                ),
              ],
            ),
          ),
        ),
        Expanded(
          // `primary: true`: pencerenin kaydırma denetleyicisi; yukarı çekince önce pencere büyür, sonra liste kayar.
          child: ListView(
            primary: true,
            // İçerik kısa olsa da (boş liste) çekince pencere büyüyüp küçülebilsin.
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(side, 0, side, side + bottomInset),
            children: [
              Row(
                children: [
                  Expanded(
                    child: ChoiceButton(
                      label: 'Yeniden eskiye',
                      selected: newestFirst,
                      expand: true,
                      fontSize: 10.5,
                      padding: EdgeInsets.symmetric(vertical: t.rem(0.375)),
                      onTap: () => ref.read(notificationOrderProvider.notifier).set(true),
                    ),
                  ),
                  SizedBox(width: t.rem(0.375)),
                  Expanded(
                    child: ChoiceButton(
                      label: 'Eskiden yeniye',
                      selected: !newestFirst,
                      expand: true,
                      fontSize: 10.5,
                      padding: EdgeInsets.symmetric(vertical: t.rem(0.375)),
                      onTap: () => ref.read(notificationOrderProvider.notifier).set(false),
                    ),
                  ),
                ],
              ),
              SizedBox(height: t.rem(0.625)),
              Row(
                children: [
                  Press(
                    onTap: anyUnread
                        ? () {
                            ref.read(notificationsProvider.notifier).markAllRead();
                            ref.read(toastProvider.notifier).show('Bütün bildirimler okundu olarak işaretlendi.');
                          }
                        : null,
                    semanticLabel: 'Hepsi okundu',
                    child: Opacity(
                      opacity: anyUnread ? 1 : 0.45,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TpIcon(TpGlyphs.checkAll, size: 14, color: t.c.accent),
                          SizedBox(width: t.rem(0.25)),
                          Text(
                            'Hepsi okundu',
                            style: t.mono(11, color: t.c.accent, weight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Spacer(),
                  Press(
                    onTap: () => ref.read(notificationsProvider.notifier).clearRead(),
                    semanticLabel: 'Okunanları sil',
                    child: Text('Okunanları sil', style: t.mono(11, color: t.c.textMuted)),
                  ),
                ],
              ),
              SizedBox(height: t.rem(0.375)),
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
                    onTap: () => ref.read(notificationsProvider.notifier).markRead(list[i].id),
                    onOpen: () => _open(context, ref, list[i]),
                  ),
            ],
          ),
        ),
      ],
    );
  }
}

class _NotificationRow extends StatelessWidget {
  const _NotificationRow({required this.notification, required this.first, required this.onTap, required this.onOpen});

  final AppNotification notification;
  final bool first;
  final VoidCallback onTap;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final n = notification;
    return Container(
      decoration: BoxDecoration(
        border: first ? null : Border(top: BorderSide(color: t.c.border)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Press(
              onTap: onTap,
              pressedOpacity: 0.85,
              semanticLabel: '${n.title}${n.unread ? ' (okunmadı)' : ''}',
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: t.rem(0.75)),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      margin: EdgeInsets.only(top: t.rem(0.375)),
                      width: t.rem(0.5),
                      height: t.rem(0.5),
                      decoration: BoxDecoration(
                        color: n.unread ? t.c.accent : Colors.transparent,
                        shape: BoxShape.circle,
                      ),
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
            ),
          ),
          SizedBox(width: t.rem(0.5)),
          Press(
            onTap: onOpen,
            semanticLabel: 'Haberi aç',
            child: Container(
              padding: EdgeInsets.all(t.rem(0.4375)),
              decoration: BoxDecoration(
                color: t.c.accentSoft,
                borderRadius: BorderRadius.circular(t.rem(0.625)),
                border: Border.all(color: t.c.accentBorder),
              ),
              child: TpIcon(TpGlyphs.arrowRight, size: 14, color: t.c.accent),
            ),
          ),
        ],
      ),
    );
  }
}
