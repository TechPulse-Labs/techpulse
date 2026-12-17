@Tags(['screenshots'])
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:techpulse/app.dart';
import 'package:techpulse/core/config.dart';
import 'package:techpulse/data/local_store.dart';
import 'package:techpulse/state/custom_areas.dart';
import 'package:techpulse/state/providers.dart';
import 'package:techpulse/ui/detail/detail_screen.dart';
import 'package:techpulse/ui/detail/rich_paragraph.dart';
import 'package:techpulse/ui/home/news_card.dart';
import 'package:techpulse/ui/onboarding.dart';
import 'package:techpulse/ui/topic_picker.dart';
import 'package:techpulse/ui/widgets/common.dart';

import '../helpers.dart';

/// Arayüzün ekran görüntüleri (açık ve koyu tema). `flutter test --tags screenshots --update-goldens` ile üretilir.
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

    /// Öğeyi görünür yapıp dokunur (yatay kayan sekmeler ve uzun sayfalar için).
    Future<void> tapIn(WidgetTester tester, Finder finder) async {
      await tester.ensureVisible(finder);
      await settle(tester);
      await tester.tap(finder);
      await settle(tester);
    }

    Future<void> scrollTo(WidgetTester tester, Finder target, {double delta = 300}) async {
      await tester.scrollUntilVisible(target, delta, scrollable: find.byType(Scrollable).last);
      await settle(tester);
    }

    testWidgets('açılış, tanıtım ve tercihler ($suffix)', (tester) async {
      usePhoneSize(tester);
      await preloadFixtureImages(tester);
      final app = await buildTestApp(onboarded: false, prefs: theme, images: true);
      AppConfig.splashMinimum = const Duration(milliseconds: 1400);
      await tester.pumpWidget(app);
      await tester.pump(const Duration(milliseconds: 800));
      await shot(tester, '00_splash');
      await settle(tester, frames: 20);
      await shot(tester, '01_onboarding');
      await tapIn(tester, find.text('Anladım'));
      await tester.tap(find.text('Yapay Zeka'));
      await tester.tap(find.text('Veri Bilimi'));
      await tester.enterText(find.byType(TextField).first, 'Esma');
      await settle(tester);
      await shot(tester, '01b_preferences');
      final list = find.descendant(of: find.byType(PreferencesScreen), matching: find.byType(Scrollable)).first;
      await tester.scrollUntilVisible(find.text('Karanlık'), 300, scrollable: list);
      await settle(tester);
      await shot(tester, '01c_preferences_end');
    });

    testWidgets('akış, detay, kavram kartı, paylaşım ve benzer haberler ($suffix)', (tester) async {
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
      await shot(tester, '04_detail_summary_background');

      final item = tester.widget<DetailScreen>(find.byType(DetailScreen)).item;
      await scrollTo(tester, find.text(item.content!.simple.sections.first.heading));
      await tester.drag(find.byType(CustomScrollView).last, const Offset(0, 120));
      await settle(tester);
      await shot(tester, '05_detail_sections');

      await tester.drag(find.byType(CustomScrollView).last, const Offset(0, 9000));
      await settle(tester);
      await tester.tap(find.text('Teknik'));
      await settle(tester);
      await tester.drag(find.byType(CustomScrollView).last, const Offset(0, -380));
      await settle(tester);
      await shot(tester, '06_detail_technical');

      // Kavram kartı
      await tester.tap(find.byType(TermChip).first);
      await settle(tester);
      await shot(tester, '07_term_sheet');
      await tester.tapAt(const Offset(200, 80));
      await settle(tester);

      // Paylaş
      await tester.tap(find.bySemanticsLabel('Paylaş'));
      await settle(tester);
      await shot(tester, '08_share_sheet');
      await tester.tapAt(const Offset(200, 80));
      await settle(tester);

      // Kaydet → bilgi kutusu ve not penceresi
      await tester.tap(find.text('Kaydet'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await shot(tester, '09_saved_toast_and_note');
      await tester.enterText(find.byType(TextField).last, 'Tez sunumu için örnek: cihaz içi görsel modeller.');
      await settle(tester);
      await tester.tap(find.text('Notu Kaydet'));
      await settle(tester, frames: 30);
      // Satır arası not
      await tester.tap(find.byType(CommentTrigger).first);
      await settle(tester);
      await tester.enterText(find.byType(TextField).last, 'Ölçüm sonuçları önemli.');
      await tester.tap(find.text('Notu Kaydet'));
      await settle(tester, frames: 30);
      await shot(tester, '10_detail_with_notes');

      // Benzer haberler
      await scrollTo(tester, find.text('Benzer Haberler'), delta: 500);
      await tester.drag(find.byType(CustomScrollView).last, const Offset(0, -260));
      await settle(tester);
      await shot(tester, '11_related');

      // Kaydedilenler
      await tester.tap(find.text('Kaydedilen').last);
      await settle(tester);
      await shot(tester, '20_saved');
    });

    testWidgets('keşfet ve alan sayfaları ($suffix)', (tester) async {
      usePhoneSize(tester);
      await preloadFixtureImages(tester);
      await tester.pumpWidget(await buildTestApp(prefs: theme, images: true));
      await settle(tester, frames: 20);
      await tester.tap(find.text('Keşfet').last);
      await settle(tester);
      await tester.tap(find.text('Göster'));
      await settle(tester);
      await shot(tester, '12_explore_weekly_open');

      await tester.tap(find.text('Yapay Zeka').first);
      await settle(tester);
      await shot(tester, '13_hub_all');
      await tapIn(tester, find.text('Modeller'));
      await shot(tester, '14_hub_models');
      await tester.tap(find.text('Keşfet').last);
      await settle(tester);

      await tester.tap(find.text('Siber Güvenlik').first);
      await settle(tester);
      await tapIn(tester, find.text('CVE ve Exploit'));
      await shot(tester, '16_hub_cve');
      await tapIn(tester, find.text('Aktif Tehditler'));
      await shot(tester, '16c_hub_active_threats');
      await tester.ensureVisible(find.text('OWASP'));
      await settle(tester);
      await tester.tap(find.text('OWASP'));
      await settle(tester);
      await shot(tester, '17_hub_owasp');
      await tester.tap(find.text('Yıl seç'));
      await settle(tester);
      await shot(tester, '17b_owasp_years');
      await tester.tap(find.text('2017'));
      await settle(tester);
      await tester.tap(find.text('Keşfet').last);
      await settle(tester);

      await tester.tap(find.text('Bulut ve DevOps').first);
      await settle(tester);
      await tester.ensureVisible(find.text('Kesintiler ve Güvenlik'));
      await settle(tester);
      await tester.tap(find.text('Kesintiler ve Güvenlik'));
      await settle(tester);
      await shot(tester, '18_hub_outages');
      await tester.tap(find.text('Keşfet').last);
      await settle(tester);

      await tester.tap(find.text('Oyun Geliştirme').first);
      await settle(tester);
      await tester.ensureVisible(find.text('Mağaza'));
      await settle(tester);
      await tester.tap(find.text('Mağaza'));
      await settle(tester);
      await shot(tester, '29_hub_store');
      await tester.tap(find.text('Keşfet').last);
      await settle(tester);

      await tester.enterText(find.byType(TextField).first, 'güvenlik');
      await settle(tester);
      await shot(tester, '30_search');
    });

    testWidgets('kendi alanları: Keşfet, alan sayfası ve ekleme penceresi ($suffix)', (tester) async {
      usePhoneSize(tester);
      await preloadFixtureImages(tester);
      final custom = [CustomArea.typed('Databricks'), CustomArea.typed('NoSQL'), CustomArea.typed('Steam')];
      await tester.pumpWidget(
        await buildTestApp(
          prefs: {
            ...theme,
            PrefKeys.interests: <String>['ai', 'data'],
            PrefKeys.customAreas: jsonEncode([for (final a in custom) a.toJson()]),
          },
          images: true,
        ),
      );
      await settle(tester, frames: 20);
      await tester.tap(find.text('Keşfet').last);
      await settle(tester);
      await tester.scrollUntilVisible(find.text('Kendi alanını ekle'), 300, scrollable: find.byType(Scrollable).last);
      await tester.drag(find.byType(Scrollable).last, const Offset(0, 180));
      await settle(tester);
      await shot(tester, '31_explore_custom_areas');
      await tapIn(tester, find.text('Databricks'));
      await shot(tester, '32_custom_hub');
      await tester.tap(find.text('Keşfet').last);
      await settle(tester);

      await tester.tap(find.text('Ayarlar').last);
      await settle(tester);
      await tester.tap(find.text('İlgilendiğiniz Alanlar'));
      await settle(tester);
      await shot(tester, '33_interests_custom');
      await tester.tap(find.text('Kendi alanını ekle'));
      await settle(tester);
      await shot(tester, '34_topic_picker');
      await tester.drag(find.byType(TopicPicker), const Offset(0, -500));
      await settle(tester);
      await shot(tester, '34b_topic_picker_groups');
      await tester.enterText(find.descendant(of: find.byType(TopicPicker), matching: find.byType(TextField)), 'veri');
      await settle(tester);
      await shot(tester, '35_topic_picker_typing');
    });

    testWidgets('ayarlar, okuma geçmişi ve bildirimler ($suffix)', (tester) async {
      usePhoneSize(tester);
      final store = MemoryStore();
      await preloadFixtureImages(tester);
      await tester.pumpWidget(await buildTestApp(prefs: theme, store: store, images: true));
      await settle(tester, frames: 20);
      // Okuma geçmişi için iki haber aç.
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.byType(NewsCard).at(i));
        await settle(tester);
        await tester.tap(find.text('Geri'));
        await settle(tester);
      }
      await tester.tap(find.text('Ayarlar').last);
      await settle(tester);
      await shot(tester, '21_settings');
      for (final (label, name) in const [
        ('Bildirimler', '21b_settings_notifications'),
        ('Okuma geçmişi', '22_history'),
        ('Yazı boyutu', '23_settings_font'),
        ('Tutulan veri', '24_settings_storage'),
        ('Hakkında', '25_settings_about'),
      ]) {
        await tester.tap(find.text(label));
        await settle(tester);
        await shot(tester, name);
        await tester.tap(find.text('Kapat').last);
        await settle(tester);
      }
      await tester.tap(find.text('Akış').last);
      await settle(tester);
      await tester.tap(find.byType(IconBoxButton).first);
      await settle(tester);
      await shot(tester, '26_home_filter');
      await tester.tap(find.text('Kapat').last);
      await settle(tester);
      await tester.tap(find.byType(IconBoxButton).at(1));
      await settle(tester);
      await shot(tester, '27_notifications');
    });
  }
}
