import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme.dart';
import '../state/providers.dart';
import 'detail/detail_screen.dart';
import 'explore/explore_screen.dart';
import 'home/home_screen.dart';
import 'saved/saved_screen.dart';
import 'settings/settings_screen.dart';
import 'widgets/common.dart';
import 'widgets/tp_glyphs.dart';
import 'widgets/tp_icon.dart';

/// Dört sekme (Akış, Keşfet, Kaydedilen, Ayarlar), haber detayı ve alt menü.
class AppShell extends ConsumerWidget {
  const AppShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tp;
    final nav = ref.watch(navProvider);
    final detail = nav.detail;
    return PopScope(
      canPop: detail == null && nav.hubArea == null,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        final controller = ref.read(navProvider.notifier);
        if (ref.read(navProvider).detail != null) {
          controller.closeDetail();
        } else {
          controller.closeHub();
        }
      },
      child: Scaffold(
        backgroundColor: t.c.bgApp,
        resizeToAvoidBottomInset: false,
        body: Stack(
          children: [
            Positioned.fill(
              // Haber açıkken alttaki sekme görünmez; ekran okuyucu da onu okumaz.
              child: ExcludeSemantics(
                excluding: detail != null,
                child: SafeArea(
                  bottom: false,
                  child: IndexedStack(
                    index: nav.tab.index,
                    children: const [HomeScreen(), ExploreScreen(), SavedScreen(), SettingsScreen()],
                  ),
                ),
              ),
            ),
            // Açık haberler yığın olarak tutulur: benzer haberden açılan habere geçilir, "Geri" bir öncekine
            // (kaldığı yere) döner. Yalnızca en üstteki görünür ve canlıdır.
            for (final open in nav.details)
              Positioned.fill(
                child: Offstage(
                  offstage: open.id != detail?.id,
                  child: TickerMode(
                    enabled: open.id == detail?.id,
                    child: ColoredBox(
                      color: t.c.bgApp,
                      child: SafeArea(
                        bottom: false,
                        child: DetailScreen(key: ValueKey(open.id), item: open),
                      ),
                    ),
                  ),
                ),
              ),
            const Positioned(left: 0, right: 0, bottom: 0, child: BottomNav()),
          ],
        ),
      ),
    );
  }
}

class BottomNav extends ConsumerWidget {
  const BottomNav({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tp;
    final tab = ref.watch(navProvider.select((n) => n.tab));
    final inset = MediaQuery.paddingOf(context).bottom;
    Widget item(AppTab value, String label, Widget Function(bool active, Color color) icon) {
      final active = tab == value;
      final color = active ? t.c.accent : t.c.textMuted;
      return Expanded(
        child: Press(
          onTap: () {
            final nav = ref.read(navProvider);
            // "Akış" zaten açıkken dokunmak, logoya dokunmak gibi akışı en üste kaydırır ve yeniler; başka bir
            // sekmeden "Akış"a dönülürken de akış en üstten başlar.
            final onHome = nav.tab == AppTab.home && nav.details.isEmpty;
            // Diğer sekmelerde de zaten açık olan sekmeye dokunmak sayfayı en üste kaydırır. Haber ya da alan sayfası
            // açıksa dokunuş önce o sekmenin ana sayfasına döndürür.
            final onSame = nav.tab == value && nav.details.isEmpty && nav.hubArea == null;
            ref.read(navProvider.notifier).selectTab(value);
            if (value == AppTab.home) {
              ref.read(homeTopProvider.notifier).request(refresh: onHome);
            } else if (onSame) {
              ref.read(tabTopProvider.notifier).request(value);
            }
          },
          semanticLabel: label,
          pressedOpacity: 0.85,
          child: Container(
            margin: EdgeInsets.symmetric(horizontal: t.rem(0.125)),
            padding: EdgeInsets.symmetric(vertical: t.rem(0.375)),
            decoration: BoxDecoration(
              color: active ? t.c.accentSoft : null,
              borderRadius: BorderRadius.circular(t.rem(0.75)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                icon(active, color),
                SizedBox(height: t.rem(0.25)),
                Text(
                  label,
                  style: t.text(10.5, weight: active ? FontWeight.w700 : FontWeight.w500, color: color, height: 1.5),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      height: 72 + inset,
      padding: EdgeInsets.only(left: t.rem(1), right: t.rem(1), bottom: inset),
      decoration: BoxDecoration(
        color: t.c.bgApp,
        border: Border(top: BorderSide(color: t.c.border)),
      ),
      child: Row(
        children: [
          item(AppTab.home, 'Akış', (a, c) => TpIcon(TpGlyphs.home, size: 20, color: c, strokeWidth: a ? 2.2 : 1.8)),
          item(
            AppTab.explore,
            'Keşfet',
            (a, c) => TpIcon(TpGlyphs.search, size: 19, color: c, strokeWidth: a ? 2.2 : 1.8),
          ),
          item(
            AppTab.saved,
            'Kaydedilen',
            (a, c) => TpIcon(TpGlyphs.bookmark, size: 19, color: c, strokeWidth: a ? 2.2 : 1.8),
          ),
          item(
            AppTab.settings,
            'Ayarlar',
            (a, c) => TpIcon(TpGlyphs.settings, size: 19, color: c, strokeWidth: a ? 2.2 : 1.8),
          ),
        ],
      ),
    );
  }
}
