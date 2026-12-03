@Tags(['screenshots'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:techpulse/app.dart';
import 'package:techpulse/state/providers.dart';
import 'package:techpulse/data/local_store.dart';
import 'package:techpulse/ui/detail/rich_paragraph.dart';
import 'package:techpulse/ui/home/news_card.dart';
import 'package:techpulse/ui/widgets/common.dart';

import '../helpers.dart';

/// Arayüzün ekran görüntüleri (açık ve koyu tema). `flutter test --tags screenshots --update-goldens` ile üretilir;
/// prototiple yan yana karşılaştırmak için kullanılır.
void main() {
  setUpAll(() async {
    await initTestLocale();
    await loadAppFonts();
  });

  for (final dark in [false, true]) {
    final suffix = dark ? 'dark' : 'light';
    final theme = {PrefKeys.theme: dark ? 'dark' : 'light'};

    Future<void> shot(WidgetTester tester, String name) async {
      await expectLater(find.byType(TechPulseApp), matchesGoldenFile('goldens/${suffix}_$name.png'));
    }

    testWidgets('tanıtım ($suffix)', (tester) async {
      usePhoneSize(tester);
      await preloadFixtureImages(tester);
      await tester.pumpWidget(await buildTestApp(onboarded: false, prefs: theme, images: true));
      await settle(tester);
      await shot(tester, '01_onboarding');
    });

    testWidgets('akış, detay ve kavram kartı ($suffix)', (tester) async {
      usePhoneSize(tester);
      await preloadFixtureImages(tester);
      await tester.pumpWidget(await buildTestApp(prefs: theme, images: true));
      await settle(tester, frames: 20);
      await shot(tester, '02_home');

      // İlk haberi aç.
      await tester.tap(find.byType(NewsCard).first);
      await settle(tester);
      await shot(tester, '03_detail');

      await tester.drag(find.byType(CustomScrollView).last, const Offset(0, -420));
      await settle(tester);
      await shot(tester, '04_detail_body');

      await tester.drag(find.byType(CustomScrollView).last, const Offset(0, 2000));
      await settle(tester);
      await tester.tap(find.text('Teknik'));
      await settle(tester);
      await tester.drag(find.byType(CustomScrollView).last, const Offset(0, -380));
      await settle(tester);
      await shot(tester, '05_detail_technical');

      // Kavram kartı
      await tester.tap(find.byType(TermChip).first);
      await settle(tester);
      await shot(tester, '06_term_sheet');
      await tester.tapAt(const Offset(200, 80));
      await settle(tester);

      // Kaydet → not penceresi
      await tester.tap(find.text('Kaydet'));
      await settle(tester);
      await shot(tester, '07_note_autoprompt');
      await tester.enterText(find.byType(TextField).last, 'Tez sunumu için örnek: cihaz içi görsel modeller.');
      await settle(tester);
      await tester.tap(find.text('Notu Kaydet'));
      await settle(tester);
      // Satır arası not
      await tester.tap(find.byType(CommentTrigger).first);
      await settle(tester);
      await tester.enterText(find.byType(TextField).last, 'Galaxy S26 ölçümü önemli.');
      await tester.tap(find.text('Notu Kaydet'));
      await settle(tester);
      await shot(tester, '08_detail_with_notes');
      await tester.drag(find.byType(CustomScrollView).last, const Offset(0, -6000));
      await settle(tester);
      await shot(tester, '09_detail_end');

      // Kaydedilenler
      await tester.tap(find.text('Kaydedilen').last);
      await settle(tester);
      await shot(tester, '15_saved');
      await tester.drag(
        find.text('Galaxy S26 ölçümü önemli.').hitTestable().evaluate().isEmpty
            ? find.byType(Wrap).first
            : find.byType(Wrap).first,
        const Offset(-120, 0),
      );
      await settle(tester);
      await shot(tester, '16_saved_swiped');
      await tester.tap(find.byType(IconBoxButton).first);
      await settle(tester);
      await shot(tester, '17_saved_filter');
    });

    testWidgets('keşfet ve alan sayfası ($suffix)', (tester) async {
      usePhoneSize(tester);
      await preloadFixtureImages(tester);
      await tester.pumpWidget(await buildTestApp(prefs: theme, images: true));
      await settle(tester, frames: 20);
      await tester.tap(find.text('Keşfet').last);
      await settle(tester);
      await shot(tester, '11_explore');
      await tester.tap(find.text('Göster ›'));
      await settle(tester);
      await tester.drag(find.byType(ListView).first, const Offset(0, -500));
      await settle(tester);
      await shot(tester, '12_explore_scrolled');
      await tester.drag(find.byType(ListView).first, const Offset(0, 1500));
      await settle(tester);
      await tester.tap(find.text('Yapay Zekâ').first);
      await settle(tester);
      await shot(tester, '13_hub');
      await tester.tap(find.text('Ajanlar'));
      await settle(tester);
      await shot(tester, '14_hub_tab');
    });

    testWidgets('kaydedilenler ve ayarlar ($suffix)', (tester) async {
      usePhoneSize(tester);
      final store = MemoryStore();
      await tester.pumpWidget(await buildTestApp(prefs: theme, store: store, images: true));
      await settle(tester, frames: 20);
      await tester.tap(find.text('Ayarlar').last);
      await settle(tester);
      await shot(tester, '18_settings');
      for (final (label, name) in const [
        ('Yazı boyutu', '19_settings_font'),
        ('Tutulan veri', '20_settings_storage'),
        ('Tüm verileri sil', '21_settings_delete'),
        ('Hakkında', '22_settings_about'),
        ('İlgilendiğiniz Alanlar', '23_interests'),
      ]) {
        await tester.tap(find.text(label));
        await settle(tester);
        await shot(tester, name);
        await tester.tap(find.text(name == '23_interests' ? 'Vazgeç' : 'Kapat').last);
        await settle(tester);
      }
      await tester.tap(find.text('Kaydedilen').last);
      await settle(tester);
      await shot(tester, '24_saved_empty');
      await tester.tap(find.text('Akış').last);
      await settle(tester);
      await tester.tap(find.byType(IconBoxButton).first);
      await settle(tester);
      await shot(tester, '25_home_filter');
      await tester.tap(find.text('Kapat').last);
      await settle(tester);
      await tester.tap(find.byType(IconBoxButton).at(1));
      await settle(tester);
      await shot(tester, '26_notifications');
    });
  }
}
