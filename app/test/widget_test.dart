import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:techpulse/background/notifier.dart';
import 'package:techpulse/core/areas.dart';
import 'package:techpulse/core/config.dart';
import 'package:techpulse/core/platform_bridge.dart';
import 'package:techpulse/core/theme.dart';
import 'package:techpulse/data/local_store.dart';
import 'package:techpulse/state/custom_areas.dart';
import 'package:techpulse/state/notification_prefs.dart';
import 'package:techpulse/state/providers.dart';
import 'package:techpulse/state/topic_match.dart';
import 'package:techpulse/ui/detail/detail_screen.dart';
import 'package:techpulse/ui/detail/rich_paragraph.dart';
import 'package:techpulse/ui/explore/custom_hub.dart';
import 'package:techpulse/ui/explore/topic_hub.dart';
import 'package:techpulse/ui/home/home_screen.dart';
import 'package:techpulse/ui/home/news_card.dart';
import 'package:techpulse/ui/onboarding.dart';
import 'package:techpulse/ui/settings/settings_screen.dart';
import 'package:techpulse/ui/shell.dart';
import 'package:techpulse/ui/splash.dart';
import 'package:techpulse/ui/topic_picker.dart';
import 'package:techpulse/ui/widgets/common.dart';
import 'package:techpulse/ui/widgets/sheet.dart';

import 'helpers.dart';

void main() {
  setUpAll(initTestLocale);

  final items = parseNews(fixture('news.json')).items.where((n) => n.readable).toList()
    ..sort((a, b) => b.publishedAt.compareTo(a.publishedAt));

  Future<void> start(
    WidgetTester tester, {
    Map<String, Object> prefs = const {},
    bool onboarded = true,
    LocalStore? store,
    FakeSource? source,
    FakeBackupIo? backup,
  }) async {
    usePhoneSize(tester);
    await tester.pumpWidget(
      await buildTestApp(prefs: prefs, onboarded: onboarded, store: store, source: source, backup: backup),
    );
    await settle(tester, frames: 16);
  }

  /// Öğeyi kaydırılabilir alanın ortasına getirip dokunur (yapışkan üst çubuğun altında kalmasın).
  Future<void> tapCentered(WidgetTester tester, Finder finder) async {
    final element = tester.element(finder);
    if (Scrollable.maybeOf(element) != null) {
      unawaited(Scrollable.ensureVisible(element, alignment: 0.5));
      await settle(tester, frames: 3);
    }
    await tester.tap(finder);
    await settle(tester);
  }

  Future<void> tapText(WidgetTester tester, String text, {bool last = false}) =>
      tapCentered(tester, last ? find.text(text).last : find.text(text).first);

  /// Alan sayfasında listelenen haber kartlarının kimlikleri (sayfanın sonuna kadar kaydırarak).
  Future<Set<String>> hubCardIds(WidgetTester tester) async {
    final ids = <String>{};
    final list = find.byType(CustomScrollView).last;
    final position = tester
        .state<ScrollableState>(find.descendant(of: list, matching: find.byType(Scrollable)).first)
        .position;
    for (var i = 0; i < 60; i++) {
      ids.addAll(tester.widgetList<NewsCard>(find.byType(NewsCard)).map((c) => c.item.id));
      if (position.pixels >= position.maxScrollExtent) break;
      await tester.drag(list, const Offset(0, -400));
      await settle(tester, frames: 3);
    }
    return ids;
  }

  Future<void> openFirstCard(WidgetTester tester) async {
    await tester.tap(find.byType(NewsCard).first);
    await settle(tester);
  }

  /// Panoya yazılanları yakalar.
  String? clipboard;
  setUp(() {
    clipboard = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') clipboard = (call.arguments as Map)['text'] as String?;
        return null;
      },
    );
  });

  testWidgets('ekran okuyucu: tanıtım, tercihler ve açık haber altındaki görünmeyen ekranı okumaz', (tester) async {
    final semantics = tester.ensureSemantics();
    usePhoneSize(tester, width: 411, height: 914);
    await tester.pumpWidget(await buildTestApp(onboarded: false));
    await settle(tester, frames: 20);
    bool exposed(String part) => find.semantics.byLabel(RegExp(RegExp.escape(part))).evaluate().isNotEmpty;

    const home = 'güncel gelişme var';
    expect(exposed('Hesap yok'), isTrue);
    expect(exposed(home), isFalse);
    await tapText(tester, 'Anladım');
    expect(exposed('İlgilendiğiniz alanlar'), isTrue);
    expect(exposed(home), isFalse);
    await tapText(tester, 'Yapay Zeka');
    await tapText(tester, 'Kaydet ve Başla');
    expect(exposed(home), isTrue);

    await openFirstCard(tester);
    expect(find.byType(DetailScreen), findsOneWidget);
    expect(exposed('Paylaş'), isTrue);
    expect(exposed(home), isFalse);
    await tapText(tester, 'Geri');
    expect(exposed(home), isTrue);
    semantics.dispose();
  });

  testWidgets('ilk açılış: açılış ekranı, tanıtım, "Anladım", tercihler ve kayıt', (tester) async {
    usePhoneSize(tester);
    final app = await buildTestApp(onboarded: false);
    AppConfig.splashMinimum = const Duration(milliseconds: 1400);
    await tester.pumpWidget(app);
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(
      find.descendant(of: find.byType(SplashScreen), matching: find.text('Teknoloji Dünyasının Nabzı Burada')),
      findsOneWidget,
    );
    await settle(tester, frames: 20);
    expect(find.byType(SplashScreen), findsNothing);

    // Tanıtım
    expect(find.text('Hesap yok, bulut takibi yok. Her şey cihazınızda.'), findsOneWidget);
    expect(find.text('Satır Arası Not ve Kişisel Arşiv'), findsOneWidget);
    await tapText(tester, 'Anladım');

    // Tercihler: alan seçmeden kaydedilemez.
    expect(find.byType(PreferencesScreen), findsOneWidget);
    expect(find.text('Tercihlerinizi Belirleyin'), findsOneWidget);
    await tapText(tester, 'Kaydet ve Başla');
    expect(find.text('Devam etmek için en az bir alan seçin ya da kendi alanınızı ekleyin.'), findsOneWidget);
    await tapText(tester, 'Veri Bilimi');
    await tapText(tester, 'Siber Güvenlik');
    await tester.enterText(find.byType(TextField).first, 'Esma');
    final prefsList = find.descendant(of: find.byType(PreferencesScreen), matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(find.byType(TpToggle), 200, scrollable: prefsList);
    // Alanlar ve "Kendi alanını ekle" düğmesiyle liste uzadı: anahtar ekranın alt kenarında, alttaki düğmenin arkasında
    // kalmasın diye biraz daha kaydırılır.
    await tester.drag(prefsList, const Offset(0, -240));
    await settle(tester);
    await tester.tap(find.byType(TpToggle).first);
    await settle(tester);
    expect(find.text('Gösterilecek'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Karanlık'), 200, scrollable: prefsList);
    await tapText(tester, 'Büyük');
    await tapText(tester, 'Karanlık');
    await tapText(tester, 'Kaydet ve Başla');

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(PrefKeys.onboardingSeen), '1');
    expect(prefs.getStringList(PrefKeys.interests), ['security', 'data']);
    expect(prefs.getString(PrefKeys.userName), 'Esma');
    expect(prefs.getBool(PrefKeys.originalTitle), isTrue);
    expect(prefs.getString(PrefKeys.font), 'large');
    expect(prefs.getString(PrefKeys.theme), 'dark');
    expect(find.text('İyi günler, Esma'), findsOneWidget);
  });

  testWidgets('akış: selam, alt yazı; Tümü en yeniden eskiye', (tester) async {
    await start(tester);
    final forYou = items.where((n) => const ['ai', 'security', 'software'].contains(n.area?.name)).length;
    expect(find.text('Seçili alanlarınızda $forYou güncel gelişme var'), findsOneWidget);
    await tapText(tester, 'Tümü');
    expect(find.text('Tüm alanlarda ${items.length} güncel gelişme listeleniyor'), findsOneWidget);
    final first = tester.widget<NewsCard>(find.byType(NewsCard).first).item;
    expect(first.id, items.first.id, reason: 'Tümü sekmesinde en son yayımlanan haber en üstte');
    // Okuma süresi hiçbir yerde gösterilmez.
    expect(find.textContaining('dk okuma'), findsNothing);
  });

  testWidgets('ilgi alanı yoksa Sizin İçin boş mesaj gösterir', (tester) async {
    await start(tester, prefs: {PrefKeys.interests: <String>[]});
    expect(find.text('Henüz ilgi alanı seçilmedi'), findsOneWidget);
    expect(find.textContaining('Henüz ilgi alanı seçmediniz.'), findsOneWidget);
  });

  testWidgets('logoya dokununca akış yenilenir; bildirim ekranın üstünde çıkar', (tester) async {
    await start(tester);
    await tester.tap(find.byType(PulseMark));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Akış güncelleniyor...'), findsOneWidget);
    await settle(tester, frames: 10);
    final toast = find.text('En üste dönüldü ve akış güncellendi.');
    expect(toast, findsOneWidget);
    expect(tester.getTopLeft(toast).dy, lessThan(120), reason: 'Bilgi kutusu ekranın üstünde');
    await settle(tester, frames: 30);
    expect(find.text('En üste dönüldü ve akış güncellendi.'), findsNothing);
  });

  testWidgets('internet yokken ilk açılışta anlaşılır mesaj', (tester) async {
    await start(tester, source: FakeSource(allFixtures(), offline: true));
    await settle(tester, frames: 40);
    expect(find.textContaining('Akış yüklenemedi.'), findsOneWidget);
  });

  testWidgets('akış filtresi; Tümü sekmesinde yalnızca zamana göre sıralama; dışarı dokununca kapanır', (tester) async {
    await start(tester);
    await tester.tap(find.byType(IconBoxButton).first);
    await settle(tester);
    expect(find.text('Akış Filtresi'), findsOneWidget);
    expect(find.text('Önerilen'), findsOneWidget);
    await tapText(tester, '1 sa');
    await tapText(tester, 'Uygula');
    final hour = items
        .where(
          (n) =>
              const ['ai', 'security', 'software'].contains(n.area?.name) &&
              testNow.difference(n.publishedAt).inMinutes <= 60,
        )
        .length;
    expect(find.text('Seçili alanlarınızda $hour güncel gelişme var'), findsOneWidget);
    await tester.tap(find.byType(IconBoxButton).first);
    await settle(tester);
    await tapText(tester, 'Sıfırla');
    // Pencerenin dışındaki boş alana dokununca kapanır.
    await tester.tapAt(const Offset(196, 40));
    await settle(tester);
    expect(find.text('Akış Filtresi'), findsNothing);

    await tapText(tester, 'Tümü');
    await tester.tap(find.byType(IconBoxButton).first);
    await settle(tester);
    expect(find.text('Önerilen'), findsNothing);
    expect(find.text('Yeniden eskiye'), findsOneWidget);
    expect(find.text('Eskiden yeniye'), findsOneWidget);
  });

  testWidgets('detay: çerçeveli Özet, hemen altında Arka Plan, başlıklar, iki yana yaslı metin, kavram kartı', (
    tester,
  ) async {
    await start(tester);
    await openFirstCard(tester);
    expect(find.text('Geri'), findsOneWidget);
    expect(find.textContaining('dk okuma'), findsNothing);
    final summary = find.text('ÖZET');
    final background = find.text('OLAYIN ARKA PLANI');
    expect(summary, findsOneWidget);
    expect(background, findsOneWidget);
    expect(tester.getTopLeft(summary).dy, lessThan(tester.getTopLeft(background).dy));
    final item = tester.widget<DetailScreen>(find.byType(DetailScreen)).item;
    final heading = item.content!.simple.sections.first.heading;
    await tester.scrollUntilVisible(find.text(heading), 300, scrollable: find.byType(Scrollable).last);
    expect(tester.getTopLeft(find.text(heading)).dy, greaterThan(tester.getTopLeft(background).dy));
    final paragraphText = tester.widget<Text>(
      find.descendant(of: find.byType(RichParagraph).first, matching: find.byType(Text)).first,
    );
    expect(paragraphText.textAlign, TextAlign.justify);

    // Kavram kartı; dışına dokununca kapanır.
    await tapCentered(tester, find.byType(TermChip).first);
    expect(find.text('Pratikte Ne İşe Yarar?'), findsOneWidget);
    await tester.tapAt(const Offset(196, 60));
    await settle(tester);
    expect(find.text('Pratikte Ne İşe Yarar?'), findsNothing);

    await tester.drag(find.byType(CustomScrollView).last, const Offset(0, 8000));
    await settle(tester);
    await tapText(tester, 'Teknik');
    expect(find.text('ÖZET'), findsOneWidget);
    await tapText(tester, 'Geri');
    expect(find.byType(NewsCard), findsWidgets);
  });

  testWidgets('okuma ilerleme çubuğu haberin sonunda doluyor, başa dönünce sıfırlanıyor', (tester) async {
    await start(tester);
    await openFirstCard(tester);
    double progress() =>
        (tester
                    .widget<CustomPaint>(
                      find.byWidgetPredicate((w) => w is CustomPaint && w.painter is ReadingProgressPainter),
                    )
                    .painter!
                as ReadingProgressPainter)
            .value;
    expect(progress(), 0);
    await tester.scrollUntilVisible(
      find.text('Orijinal haberi kaynağından incele →'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.drag(find.byType(CustomScrollView).last, const Offset(0, -200));
    await settle(tester);
    expect(progress(), 1, reason: 'Haberin sonu göründüğünde çubuk dolu (benzer haberler sayılmaz)');
    await tester.drag(find.byType(CustomScrollView).last, const Offset(0, 20000));
    await settle(tester);
    expect(progress(), 0);
  });

  testWidgets('benzer haberler: alttan açılan haber, Geri ile önceki habere dönülür', (tester) async {
    await start(tester);
    await openFirstCard(tester);
    final first = tester.widget<DetailScreen>(find.byType(DetailScreen)).item;
    await tester.scrollUntilVisible(find.text('Benzer Haberler'), 400, scrollable: find.byType(Scrollable).last);
    await tester.scrollUntilVisible(find.byType(NewsCard).last, 300, scrollable: find.byType(Scrollable).last);
    final related = find.descendant(of: find.byType(DetailScreen), matching: find.byType(NewsCard));
    expect(related, findsWidgets);
    final next = tester.widget<NewsCard>(related.first).item;
    await tapCentered(tester, related.first);
    expect(find.text(next.title), findsWidgets);
    expect(next.id, isNot(first.id));
    await tapText(tester, 'Geri', last: true);
    expect(find.text(first.title), findsWidgets);
  });

  testWidgets('orijinal başlık varsayılan olarak gizli, ayar açıksa görünür', (tester) async {
    await start(tester);
    await openFirstCard(tester);
    final item = tester.widget<DetailScreen>(find.byType(DetailScreen)).item;
    expect(find.text(item.titleOriginal), findsNothing);
  });

  testWidgets('orijinal başlık ayarı açıksa detayda görünür', (tester) async {
    await start(tester, prefs: {PrefKeys.originalTitle: true});
    await openFirstCard(tester);
    final item = tester.widget<DetailScreen>(find.byType(DetailScreen)).item;
    expect(find.text(item.titleOriginal), findsOneWidget);
  });

  testWidgets('paragraf notu: vazgeçince haber kaydedilmez, "Notu Kaydet" ile notla birlikte kaydedilir', (
    tester,
  ) async {
    await start(tester);
    await openFirstCard(tester);
    await tapCentered(tester, find.byType(CommentTrigger).first);
    expect(find.text('1. Paragraf Çalışma Notu'), findsOneWidget);
    await tapText(tester, 'Vazgeç');
    expect(find.text('Kaydet'), findsOneWidget, reason: 'Haber kaydedilmedi');
    expect(find.text('Kaydedildi'), findsNothing);

    await tapCentered(tester, find.byType(CommentTrigger).first);
    await tester.enterText(find.byType(TextField).last, 'Paragraf notum');
    await tapText(tester, 'Notu Kaydet');
    expect(find.text('Haber, çalışma notuyla birlikte kaydedilenlere eklendi.'), findsOneWidget);
    expect(find.text('Kaydedildi'), findsOneWidget);
    expect(find.text('Paragraf notum'), findsOneWidget);
  });

  testWidgets('kaydet → not → kaydedilenlerde not ve paragraf notu; arama ve silme', (tester) async {
    await start(tester);
    await openFirstCard(tester);
    await tapText(tester, 'Kaydet');
    expect(find.text('Haber kaydedilenlere eklendi.'), findsOneWidget);
    expect(find.text('Çalışma Notu Ekle'), findsOneWidget);
    expect(find.text('Atla'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'Tez için örnek');
    await settle(tester);
    expect(find.text('3 / 100 kelime'), findsOneWidget);
    await tapText(tester, 'Notu Kaydet');
    expect(find.text('Çalışma notu kaydedildi.'), findsOneWidget);
    expect(find.text('Kaydedildi'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('KİŞİSEL ÇALIŞMA NOTUN'), 500, scrollable: find.byType(Scrollable).last);
    expect(find.text('Tez için örnek'), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView).last, const Offset(0, 8000));
    await settle(tester);

    // Satır arası not
    await tapCentered(tester, find.byType(CommentTrigger).first);
    expect(find.text('1. Paragraf Çalışma Notu'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'Paragraf notum');
    await tapText(tester, 'Notu Kaydet');
    expect(find.text('Paragraf notum'), findsOneWidget);

    await tapText(tester, 'Kaydedilen', last: true);
    expect(find.text('1 paragraf notu'), findsOneWidget);
    expect(find.text('Tez için örnek'), findsOneWidget);
    expect(find.text('• AZ ÖNCE'), findsOneWidget);

    // Not ve paragraf notunda arama
    await tester.enterText(find.byType(TextField).first, 'paragraf notum');
    await settle(tester);
    expect(find.text('Tez için örnek'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'bulunmayan');
    await settle(tester);
    expect(find.text('Arama veya filtreye uygun kaydedilmiş içerik bulunamadı.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '');
    await settle(tester);

    // Sola kaydırıp sil
    await tester.drag(find.text('Tez için örnek'), const Offset(-120, 0));
    await settle(tester);
    await tester.tap(find.text('Sil'));
    await settle(tester);
    expect(find.text('Arama veya filtreye uygun kaydedilmiş içerik bulunamadı.'), findsOneWidget);
  });

  testWidgets('paylaş: başlık ve haber bağlantısı kopyalanır; uygulama yoksa bilgi verilir', (tester) async {
    await start(tester);
    await openFirstCard(tester);
    final item = tester.widget<DetailScreen>(find.byType(DetailScreen)).item;
    await tester.tap(find.bySemanticsLabel('Paylaş'));
    await settle(tester);
    expect(find.text('Haberi Paylaş'), findsOneWidget);
    for (final name in ['WhatsApp', 'Instagram', 'SMS', 'Telegram']) {
      expect(find.text(name), findsOneWidget);
    }
    await tapText(tester, 'WhatsApp');
    // Platform kanalının yanıtı gerçek zamanda gelir (testte WhatsApp yok).
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await settle(tester, frames: 3);
    expect(find.textContaining('WhatsApp açılamadı.'), findsOneWidget);
    await tapText(tester, 'Bağlantıyı Kopyala');
    expect(clipboard, '${item.title}\nhttps://techpulse-labs.github.io/techpulse/h/${item.id}');
    expect(find.text('Başlık ve haber bağlantısı panoya kopyalandı.'), findsOneWidget);
  });

  testWidgets('paylaşılan bağlantı uygulamada haberi açar (açılış ekranından sonra)', (tester) async {
    await start(tester);
    final target = items[3];
    PlatformBridge.link.value = 'https://techpulse-labs.github.io/techpulse/h/${target.id}';
    await tester.pump();
    expect(find.byType(SplashScreen), findsOneWidget);
    await settle(tester, frames: 20);
    expect(find.byType(SplashScreen), findsNothing);
    expect(tester.widget<DetailScreen>(find.byType(DetailScreen)).item.id, target.id);
  });

  testWidgets('telefon bildirimine dokununca haber açılır', (tester) async {
    await start(tester);
    final target = items[5];
    PhoneNotifications.opened.value = target.id;
    await settle(tester, frames: 20);
    expect(tester.widget<DetailScreen>(find.byType(DetailScreen)).item.id, target.id);
  });

  testWidgets('alan sayfası akıştan düşmüş haberleri arşiv kartlarından gösterir; kart arşivden açılır', (
    tester,
  ) async {
    final base = items.firstWhere((n) => n.area == Area.data && n.subtopic == 'Veri Mühendisliği');
    final old = {
      ...base.raw,
      'id': 'arsiv1',
      'url': 'https://example.com/arsiv1',
      'publishedAt': '2026-11-15T09:00:00.000Z',
    };
    final card = {...old, 'content': null, 'archived': true};
    final source = FakeSource({
      ...allFixtures(),
      'archive/cards.json': jsonEncode({
        'schemaVersion': 1,
        'generatedAt': '2026-12-03T13:00:00Z',
        'items': [card],
      }),
      'archive/index.json': jsonEncode({
        'schemaVersion': 1,
        'generatedAt': '2026-12-03T13:00:00Z',
        'ids': {'arsiv1': '2026-11-15'},
      }),
      'archive/2026-11-15.json': jsonEncode({
        'schemaVersion': 1,
        'generatedAt': '2026-12-03T13:00:00Z',
        'items': [old],
      }),
    });
    await start(tester, source: source);
    expect(
      tester.widgetList<NewsCard>(find.byType(NewsCard)).any((c) => c.item.id == 'arsiv1'),
      isFalse,
      reason: 'ana akış bir haftalık; arşiv kartları yalnızca gerektiğinde',
    );
    await tapText(tester, 'Keşfet', last: true);
    await tapText(tester, 'Veri Bilimi');
    await tapText(tester, 'Veri Mühendisliği');
    final ids = await hubCardIds(tester);
    expect(ids, contains('arsiv1'));
    expect(ids, contains(base.id));
    await tapCentered(tester, find.byWidgetPredicate((w) => w is NewsCard && w.item.id == 'arsiv1'));
    await settle(tester, frames: 10);
    final opened = tester.widget<DetailScreen>(find.byType(DetailScreen)).item;
    expect(opened.id, 'arsiv1');
    expect(opened.content, isNotNull, reason: 'metin günün arşiv dosyasından okunur');
  });

  testWidgets('keşfet: arama, Gizle ⌄; alan sayfası Tümü ile başlar, kartlar görselli, açıklama özet cümlesi', (
    tester,
  ) async {
    await start(tester);
    await tapText(tester, 'Keşfet', last: true);
    expect(find.text('Bu Hafta Ne Değişti?'), findsOneWidget);
    expect(find.text('ALANLAR'), findsOneWidget);
    await tapText(tester, 'Göster');
    expect(find.text('Gizle'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'bulut');
    await settle(tester);
    expect(find.text('Bulut & DevOps'), findsWidgets);
    expect(find.text('Oyun Geliştirme'), findsNothing);
    await tester.enterText(find.byType(TextField).first, '');
    await settle(tester);

    await tapText(tester, 'Veri Bilimi');
    final tabs = ['Tümü', 'Veri Kaynakları', 'Veri Mühendisliği', 'Kütüphaneler'];
    final xs = [for (final tab in tabs) tester.getTopLeft(find.text(tab).first).dx];
    expect(xs, orderedEquals([...xs]..sort()), reason: 'Sekmeler: Tümü, sonra alt başlıklar');
    expect(find.text('Yazılar'), findsNothing, reason: 'Yazılar ayrı sekme değil; yazılar Tümü’de');
    expect(find.textContaining('Veri Bilimi alanındaki bütün haberler'), findsOneWidget);
    expect(find.byType(NewsImage), findsWidgets);

    await tapText(tester, 'Veri Mühendisliği');
    expect(find.textContaining('Spark, Kafka, Airflow, dbt ve lakehouse'), findsOneWidget, reason: 'bilgi kartı');
    // Sekmelerde yalnızca haberler var: veri bölümleri ve sürüm listeleri yok.
    for (final gone in ['Öne Çıkan Veri Setleri', 'Son Sürümler', 'İlgili Haberler', 'pandas']) {
      expect(find.text(gone), findsNothing, reason: gone);
    }
    expect(await hubCardIds(tester), {
      for (final n in items)
        if (n.area == Area.data && n.subtopic == 'Veri Mühendisliği') n.id,
    });
    await tapText(tester, 'Keşfet');
    expect(find.text('ALANLAR'), findsOneWidget);
  });

  testWidgets('alan sayfasındaki "<- Keşfet" en az 48 dp; açık sekmeye yeniden dokununca sayfa en üste kayar', (
    tester,
  ) async {
    await start(tester);
    // Kısa ekran: Ayarlar da kaydırılabilir olsun.
    usePhoneSize(tester, height: 560);
    await settle(tester);
    final nav = find.byType(BottomNav);
    Finder navTab(String label) => find.descendant(of: nav, matching: find.text(label));
    ScrollPosition position(Finder view) =>
        tester.state<ScrollableState>(find.descendant(of: view, matching: find.byType(Scrollable)).first).position;

    await tester.tap(navTab('Keşfet'));
    await settle(tester);
    await tapText(tester, 'Veri Bilimi');
    final back = find.ancestor(
      of: find.descendant(of: find.byType(TopicHub), matching: find.text('Keşfet')),
      matching: find.byType(Press),
    );
    final size = tester.getSize(back.first);
    expect(size.height, greaterThanOrEqualTo(48));
    expect(size.width, greaterThanOrEqualTo(48));
    // Yazının 18 px üstüne dokunmak da geri götürür (eskiden yalnızca 16 px'lik yazı satırı dokunulabilirdi).
    await tester.tapAt(
      tester.getCenter(find.descendant(of: back.first, matching: find.text('Keşfet'))) - const Offset(0, 18),
    );
    await settle(tester);
    expect(find.byType(TopicHub), findsNothing);
    expect(find.text('ALANLAR'), findsOneWidget);

    for (final (label, view) in [
      ('Keşfet', find.byType(ListView).first),
      ('Ayarlar', find.descendant(of: find.byType(SettingsScreen), matching: find.byType(CustomScrollView))),
    ]) {
      if (label != 'Keşfet') {
        await tester.tap(navTab(label));
        await settle(tester);
      }
      position(view).jumpTo(min(300, position(view).maxScrollExtent));
      await settle(tester);
      expect(position(view).pixels, greaterThan(0), reason: label);
      await tester.tap(navTab(label));
      await settle(tester, frames: 30);
      expect(position(view).pixels, 0, reason: label);
    }
  });

  testWidgets('keşfet araması: haberler, alan sekmeleri ve OWASP başlıkları aranır; popüler kutuda', (tester) async {
    await start(tester);
    await tapText(tester, 'Keşfet', last: true);
    // "Şu an popüler" çerçeveli bir kutuda.
    final popularBox = find.ancestor(of: find.text('1').first, matching: find.byType(Container));
    expect(popularBox, findsWidgets);

    Future<void> search(String q) async {
      await tester.enterText(find.byType(TextField).first, q);
      await settle(tester);
    }

    // Arama haberlerde, alan sekmelerinde ve OWASP risklerinde yapılır; kaldırılan veri listeleri aranmaz.
    await search('Kesintiler');
    expect(find.text('ALANLAR VE KONULAR'), findsOneWidget);
    expect(find.text('Kesintiler ve Güvenlik'), findsWidgets);
    expect(find.text('ALANLAR'), findsNothing, reason: 'arama sürerken Keşfet bölümleri gizlenir');

    await search('Resident Evil');
    expect(find.text('POPÜLER OYUNLAR'), findsNothing);
    await search('ergo');
    expect(find.text('MODELLER'), findsNothing);

    await search('sunucu taraflı istek');
    expect(find.text('OWASP TOP 10'), findsOneWidget);

    final word = items.first.title.split(' ').firstWhere((w) => w.length > 5);
    await search(word);
    expect(find.text('HABERLER VE YAZILAR'), findsOneWidget);
    await tapText(tester, items.first.title);
    expect(find.byType(DetailScreen), findsOneWidget);
    await tapText(tester, 'Geri');

    await search('zzzzqqq');
    expect(find.textContaining('için sonuç bulunamadı'), findsOneWidget);
    await search('');
    expect(find.text('ALANLAR'), findsOneWidget);
  });

  testWidgets('alan sayfası: yeni sekmeler; Tümü ve alt başlık sekmelerinde yalnızca haberler', (tester) async {
    await start(tester);
    await tapText(tester, 'Keşfet', last: true);
    await tapText(tester, 'Oyun Geliştirme');
    for (final tab in ['Tümü', 'Oyun Motorları', 'Grafik ve Shader', 'Fizik ve AI']) {
      expect(find.text(tab), findsWidgets, reason: tab);
    }
    expect(find.text('Yazılar'), findsNothing);
    expect(find.text('Popüler Oyunlar'), findsNothing);
    expect(await hubCardIds(tester), {
      for (final n in items)
        if (n.area == Area.gamedev) n.id,
    }, reason: 'Tümü: alanın bütün haberleri');

    await tester.drag(find.byType(CustomScrollView).last, const Offset(0, 20000));
    await settle(tester);
    await tapText(tester, 'Oyun Motorları');
    expect(find.textContaining('Unity, Unreal, Godot ve Bevy'), findsOneWidget, reason: 'sekmenin bilgi kartı');
    expect(find.text('Son Sürümler'), findsNothing);
    expect(find.byType(NewsCard), findsNothing);
    expect(find.textContaining('Bu konuda seçili kriterlere uygun haber henüz yok'), findsOneWidget);

    await tester.drag(find.byType(SingleChildScrollView).first, const Offset(-1200, 0));
    await settle(tester);
    await tapText(tester, 'Mağaza');
    expect(find.text('Steam’de Çok Satanlar'), findsNothing, reason: 'veri listeleri kaldırıldı, yalnızca haberler');
    expect(find.text('İlgili Haberler'), findsNothing);
    final related = {
      for (final n in items)
        if (n.area == Area.gamedev && n.subtopic == 'Mağaza') n.id,
    };
    expect(related, isNotEmpty);
    expect(await hubCardIds(tester), related, reason: 'yalnızca oyun alanının Mağaza haberleri');
  });

  testWidgets('görseli olmayan haberde alanın kapak görseli gösterilir', (tester) async {
    for (final area in Area.values) {
      await tester.pumpWidget(
        MaterialApp(
          home: Tp(
            c: TpColors.light,
            root: 16,
            child: SizedBox(width: 360, height: 144, child: NewsImage(url: null, area: area)),
          ),
        ),
      );
      final image = tester.widget<Image>(find.byType(Image));
      expect((image.image as AssetImage).assetName, 'assets/covers/${area.name}.webp');
      expect(image.fit, BoxFit.cover);
    }
  });

  testWidgets('detay: temel kavram renkli, kalın ve noktalı alt çizgili; dokununca açıklama ve Türkçesi', (
    tester,
  ) async {
    await start(tester);
    // Editörün açıklamadığı bir temel kavram: API (aynı haberde editörün açıkladığı kavramlar işaretlenmez).
    final item = items.firstWhere((n) => n.id.startsWith('b2c844cd'));
    final container = ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
    container.read(navProvider.notifier).openDetail(item);
    await settle(tester);
    final basic = find.descendant(of: find.byType(RichParagraph), matching: find.text('API'));
    expect(basic, findsOneWidget, reason: 'temel kavram yalnızca ilk geçtiği yerde işaretlenir');
    final style = tester.widget<Text>(basic).style!;
    expect(style.fontWeight, FontWeight.w600, reason: 'temel kavram kalın');
    expect(style.decoration, TextDecoration.underline, reason: 'temel kavram noktalı alt çizgili');
    expect(style.decorationStyle, TextDecorationStyle.dotted);
    await tapCentered(tester, basic);
    expect(find.text('API (Application Programming Interface)'), findsOneWidget);
    expect(find.text('Türkçesi: Uygulama programlama arayüzü', findRichText: true), findsOneWidget);
    expect(find.text('YAZILIM'), findsOneWidget);
  });

  testWidgets('ayarlar: ilk açılışta yazılan isim kutuda görünür, × ile temizlenip yenisi yazılır', (tester) async {
    await start(tester);
    final container = ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
    // Ayarlar ekranı uygulama açılırken kurulur; isim sonradan (tercih ekranında) kaydedilir.
    container.read(settingsProvider.notifier).setName('Ayşe');
    await settle(tester);
    await tapText(tester, 'Ayarlar', last: true);
    final field = find.byType(TextField).first;
    expect(tester.widget<TextField>(field).controller!.text, 'Ayşe');
    await tester.tap(find.bySemanticsLabel('Yazıyı temizle').first);
    await settle(tester);
    expect(tester.widget<TextField>(field).controller!.text, isEmpty);
    await tester.enterText(field, 'Ayşecik');
    await tapText(tester, 'Kaydet');
    expect(container.read(settingsProvider).name, 'Ayşecik');
  });

  testWidgets('ayarlar: bildirimler penceresinde alan başına düzey ve kritik açık uyarıları', (tester) async {
    await start(tester);
    final container = ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
    container.read(settingsProvider.notifier).setInterests([Area.ai, Area.security]);
    await settle(tester);
    await tapText(tester, 'Ayarlar', last: true);
    await tapText(tester, 'Bildirimler');
    expect(find.text('Telefon bildirimleri'), findsOneWidget);
    expect(find.text('Kritik açık uyarıları'), findsOneWidget);
    // Seçili iki alan; her birinde Tümü / Önemli / Kapalı. Varsayılan "Önemli".
    expect(find.text('Önemli'), findsNWidgets(2));
    expect(find.text('Bulut & DevOps'), findsNothing, reason: 'yalnızca seçili alanlar');
    final prefs = container.read(notificationPrefsProvider);
    expect(prefs.levelOf(Area.ai), NotifyLevel.important);
    expect(prefs.securityAlerts, isTrue);

    await tester.tap(find.text('Kapalı').first);
    await settle(tester);
    expect(container.read(notificationPrefsProvider).levelOf(Area.ai), NotifyLevel.off);
    // Pencere ayarların üstünde: son anahtar "Kritik açık uyarıları" (arkadaki "Orijinal başlık" değil).
    await tester.tap(find.byType(TpToggle).last);
    await settle(tester);
    expect(container.read(notificationPrefsProvider).securityAlerts, isFalse);
    expect(container.read(settingsProvider).showOriginalTitle, isFalse);
    await tester.tap(find.text('Tümü').last);
    await settle(tester);
    expect(container.read(notificationPrefsProvider).levelOf(Area.security), NotifyLevel.all);
  });

  testWidgets('akış: alt menüde zaten açık olan Akış’a dokununca en üste kayar ve yenilenir', (tester) async {
    await start(tester);
    final scrollable = find.descendant(of: find.byType(HomeScreen), matching: find.byType(Scrollable)).first;
    await tester.drag(scrollable, const Offset(0, -1500));
    await settle(tester);
    double offset() => tester.state<ScrollableState>(scrollable).position.pixels;
    expect(offset(), greaterThan(300));
    await tapText(tester, 'Akış', last: true);
    expect(offset(), 0);
    expect(find.text('En üste dönüldü ve akış güncellendi.'), findsOneWidget);
  });

  testWidgets('yapay zeka ve siber güvenlik: sekmelerde veri bölümü yok; OWASP sekmesi ve yıl seçimi', (tester) async {
    await start(tester);
    await tapText(tester, 'Keşfet', last: true);
    await tapText(tester, 'Yapay Zeka');
    await tapText(tester, 'Modeller');
    for (final gone in ['Öne Çıkan Modeller', 'Son Sürümler', 'Günün Makaleleri', 'Öne Çıkan Veri Setleri']) {
      expect(find.text(gone), findsNothing, reason: gone);
    }
    expect(await hubCardIds(tester), {
      for (final n in items)
        if (n.area == Area.ai && n.subtopic == 'Modeller') n.id,
    });
    await tapText(tester, 'Keşfet');

    await tapText(tester, 'Siber Güvenlik');
    await tapText(tester, 'CVE ve Exploit');
    // Güvenlik açığı bülteni: varsayılan eşik 7.0+, aktif istismar edilen açık en üstte.
    expect(find.text('Güvenlik Açığı Bülteni'), findsOneWidget);
    expect(find.text('Son 3 günde CVSS 7.0 ve üstü 3 açık · aktif istismar edilenler üstte'), findsOneWidget);
    expect(find.text('CVE-2026-44444'), findsNothing);
    await tapText(tester, '9.0+ Kritik');
    expect(find.text('CVE-2026-22222'), findsNothing);
    await tapText(tester, '4.0+ Orta');
    expect(find.text('CVE-2026-44444'), findsWidgets, reason: 'bülten metni olmayan kayıtta ad da kimliktir');
    await tapText(tester, '7.0+ Yüksek');
    await tapText(tester, 'Fortinet FortiOS bellek taşması açığı');
    for (final text in ['Aktif İstismar Uyarısı', 'Açık Bilgileri', 'Önerilen Önlemler', 'Teknik Ayrıntılar']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.text('Ürünün gecikmeden 7.4.6 ya da daha yeni bir sürüme güncellenmesi'), findsOneWidget);
    // Çevrilmiş açıklama gösterilir, İngilizcesi gösterilmez.
    expect(find.textContaining('FortiOS SSL-VPN bileşenindeki'), findsOneWidget);
    expect(find.text('Kayıttaki özgün açıklama (İngilizce)'), findsNothing);
    await tapText(tester, 'Kapat');
    expect(find.text('Açık Bilgileri'), findsNothing);
    // Bülten kartına inilince sekmeler görünümden çıktı: sayfanın başına dönülür.
    await tester.drag(find.byType(CustomScrollView).last, const Offset(0, 20000));
    await settle(tester);
    await tapText(tester, 'Aktif Tehditler');
    expect(find.text('Aktif Olarak Sömürülen Açıklar'), findsNothing);
    expect(await hubCardIds(tester), {
      for (final n in items)
        if (n.area == Area.security && n.subtopic == 'Aktif Tehditler') n.id,
    });

    await tester.drag(find.byType(CustomScrollView).last, const Offset(0, 20000));
    await settle(tester);
    await tester.drag(find.byType(SingleChildScrollView).first, const Offset(-1200, 0));
    await settle(tester);
    await tapText(tester, 'OWASP');
    expect(find.text('OWASP Top 10 · 2025'), findsOneWidget);
    expect(find.text('Yazılım Tedarik Zinciri Hataları'), findsOneWidget);
    // Yıllar yan yana değil, açılır listede.
    expect(find.text('2021'), findsNothing);
    await tapText(tester, 'Yıl seç');
    for (final year in ['2025', '2021', '2017', '2013', '2010', '2007', '2004', '2003']) {
      expect(find.text(year), findsWidgets);
    }
    await tapText(tester, '2021');
    expect(find.text('OWASP Top 10 · 2021'), findsOneWidget);
    expect(find.text('Sunucu Taraflı İstek Sahteciliği (SSRF)'), findsOneWidget);
  });

  testWidgets('bulut: Kesintiler ve Güvenlik sekmesinde yalnızca konusunu anlatan haberler', (tester) async {
    await start(tester);
    await tapText(tester, 'Keşfet', last: true);
    await tapText(tester, 'Bulut & DevOps');
    await tester.drag(find.byType(SingleChildScrollView).first, const Offset(-1200, 0));
    await settle(tester);
    await tapText(tester, 'Kesintiler ve Güvenlik');
    expect(find.text('Son Kesintiler'), findsNothing);
    final related = {
      for (final n in items)
        if (n.area == Area.cloud && n.subtopic == 'Kesintiler ve Güvenlik') n.id,
    };
    expect(related, isNotEmpty);
    expect(await hubCardIds(tester), related);
  });

  testWidgets('gündemdeki konuya dokununca alan sayfası o sekmeyle açılır', (tester) async {
    await start(tester);
    await tapText(tester, 'Keşfet', last: true);
    await tapCentered(tester, find.textContaining('#1').first);
    expect(find.text('Tümü'), findsWidgets);
    expect(await hubCardIds(tester), isNotEmpty);
  });

  testWidgets('bildirimler: sıralama, dokununca okundu, ok ile haber açılır, hepsi okundu, okunanlar silinir', (
    tester,
  ) async {
    await start(tester, prefs: {PrefKeys.interests: <String>[]});
    await tester.tap(find.byType(IconBoxButton).at(1));
    await settle(tester);
    expect(find.text('Bildirimler'), findsOneWidget);
    expect(find.text('Yeniden eskiye'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    final stored = (jsonDecode(prefs.getString(PrefKeys.notifications)!) as List<dynamic>).cast<Map<String, dynamic>>();
    expect(stored.length, greaterThan(1));
    stored.sort((a, b) => (b['publishedAt'] as String).compareTo(a['publishedAt'] as String));
    final newest = stored.first['title'] as String;
    final oldest = stored.last['title'] as String;
    expect(tester.getTopLeft(find.text(newest)).dy, lessThan(tester.getTopLeft(find.text(oldest)).dy));
    await tapText(tester, 'Eskiden yeniye');
    expect(tester.getTopLeft(find.text(oldest)).dy, lessThan(tester.getTopLeft(find.text(newest)).dy));
    expect(prefs.getString(PrefKeys.notificationOrder), 'oldest');
    await tapText(tester, 'Yeniden eskiye');

    // Satıra dokunmak yalnızca okundu yapar.
    await tester.tap(find.text(newest));
    await settle(tester);
    expect(find.text('Bildirimler'), findsOneWidget);
    expect(find.byType(DetailScreen), findsNothing);
    final afterTap = (jsonDecode(prefs.getString(PrefKeys.notifications)!) as List<dynamic>)
        .cast<Map<String, dynamic>>();
    expect(afterTap.firstWhere((n) => n['title'] == newest)['unread'], isFalse);

    // Ok haberi açar.
    await tester.tap(find.bySemanticsLabel('Haberi aç').first);
    await settle(tester);
    expect(find.byType(DetailScreen), findsOneWidget);
    await tapText(tester, 'Geri');

    await tester.tap(find.byType(IconBoxButton).at(1));
    await settle(tester);
    await tapText(tester, 'Hepsi okundu');
    final all = (jsonDecode(prefs.getString(PrefKeys.notifications)!) as List<dynamic>).cast<Map<String, dynamic>>();
    expect(all.every((n) => n['unread'] == false), isTrue);
    await tapText(tester, 'Okunanları sil');
    expect(find.text(newest), findsNothing);
    expect(find.text('Seçili alanlarınızda yeni bildirim bulunmuyor.'), findsOneWidget);
  });

  testWidgets('bildirimler: yukarı çekince tam sayfa olur, başlık sabit kalır, sıralama listeyle kayar', (
    tester,
  ) async {
    final seeded = [
      for (var i = 0; i < 40; i++)
        AppNotification(
          id: 'deneme-$i',
          area: Area.ai,
          title: 'Deneme bildirimi $i',
          publishedAt: testNow.subtract(Duration(hours: 1, minutes: i)),
          unread: true,
        ).toJson(),
    ];
    await start(tester, prefs: {PrefKeys.interests: <String>[], PrefKeys.notifications: jsonEncode(seeded)});
    await tester.tap(find.byType(IconBoxButton).at(1));
    await settle(tester);

    final screen = tester.view.physicalSize.height / tester.view.devicePixelRatio;
    final top = tester.view.padding.top / tester.view.devicePixelRatio;
    final surface = find.byKey(tpSheetSurfaceKey);
    final list = find.descendant(of: find.byType(DraggableScrollableSheet), matching: find.byType(Scrollable)).first;
    // Açılışta ekranın %80'i.
    expect(tester.getSize(surface).height, moreOrLessEquals(screen * 0.8, epsilon: 2));
    // Sıralama düğmeleri kaydırılan listenin içinde, başlık dışında.
    expect(find.descendant(of: list, matching: find.text('Yeniden eskiye')), findsOneWidget);
    expect(find.descendant(of: list, matching: find.text('Bildirimler')), findsNothing);

    // Liste yukarı çekilince önce pencere tam sayfa olur.
    await tester.drag(list, const Offset(0, -300));
    await settle(tester);
    expect(tester.getSize(surface).height, moreOrLessEquals(screen - top, epsilon: 2));

    // Sonra liste kayar: sıralama görünümden çıkar, başlık yerinde kalır.
    final headerTop = tester.getTopLeft(find.text('Bildirimler')).dy;
    await tester.drag(list, const Offset(0, -900));
    await settle(tester);
    expect(find.text('Bildirimler').hitTestable(), findsOneWidget);
    expect(find.text('Kapat').hitTestable(), findsOneWidget);
    expect(find.textContaining('En fazla 50 kayıt').hitTestable(), findsOneWidget);
    expect(tester.getTopLeft(find.text('Bildirimler')).dy, moreOrLessEquals(headerTop, epsilon: 1));
    expect(find.text('Yeniden eskiye').hitTestable(), findsNothing);
    expect(tester.getSize(surface).height, moreOrLessEquals(screen - top, epsilon: 2));

    // Başlıktan aşağı çekince pencere kapanır.
    await tester.drag(find.text('Bildirimler'), Offset(0, screen));
    await settle(tester);
    expect(find.text('Bildirimler'), findsNothing);
  });

  testWidgets('ayarlar: isim, alanlar, tema, yazı boyutu, okuma geçmişi ve tüm verileri sil', (tester) async {
    await start(tester);
    await openFirstCard(tester);
    final read = tester.widget<DetailScreen>(find.byType(DetailScreen)).item;
    await tapText(tester, 'Geri');
    await tapText(tester, 'Ayarlar', last: true);
    await tester.enterText(find.byType(TextField).first, '  Esma   Nur ');
    await settle(tester);
    await tapText(tester, 'Kaydet');
    expect(find.text('İsminiz kaydedildi: Esma Nur'), findsOneWidget);
    expect(find.text('8 / 42 karakter'), findsOneWidget);

    await tapText(tester, 'İlgilendiğiniz Alanlar');
    await tapText(tester, 'Tümünü seç');
    await tapText(tester, 'Seçimi Kaydet');
    expect(find.text('Tüm alanlar (10)'), findsOneWidget);

    await tapText(tester, 'Karanlık');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(PrefKeys.theme), 'dark');

    await tapText(tester, 'Yazı boyutu');
    await tapText(tester, 'Büyük');
    await tapText(tester, 'Kapat', last: true);
    expect(find.text('Büyük ›'), findsOneWidget);

    // Okuma geçmişi
    expect(find.text('1 haber ›'), findsOneWidget);
    await tapText(tester, 'Okuma geçmişi');
    expect(find.text('Okuma Geçmişi'), findsOneWidget);
    await tapText(tester, read.title);
    expect(tester.widget<DetailScreen>(find.byType(DetailScreen)).item.id, read.id);
    await tapText(tester, 'Geri');

    await tapText(tester, 'Tüm verileri sil');
    await tapText(tester, 'Evet, Tüm Verileri Sil');
    expect(find.text('Tüm kayıtlar, notlar, okuma geçmişi ve tercihler sıfırlandı.'), findsOneWidget);
    expect(find.text('Normal ›'), findsOneWidget);
    expect(find.text('0 haber ›'), findsOneWidget);
    expect(find.text('Yapay Zeka, Siber Güvenlik, Web & Yazılım'), findsOneWidget);

    await tapText(tester, 'Akış', last: true);
    expect(find.text('İyi günler'), findsOneWidget);
  });

  testWidgets('yedek: JSON ve PDF dışa aktarılır, JSON geri yüklenir, geçersiz dosya reddedilir', (tester) async {
    final backup = FakeBackupIo();
    await start(tester, backup: backup);
    await openFirstCard(tester);
    await tapText(tester, 'Kaydet');
    await tapText(tester, 'Atla');
    await tapText(tester, 'Ayarlar', last: true);
    await tapText(tester, 'Tutulan veri');
    expect(find.text('Kaydedilenler ve notlar (1 kayıt)'), findsOneWidget);

    await tapText(tester, 'JSON Yedeği');
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await settle(tester);
    expect(find.text('JSON yedeği hazırlandı: techpulse-yedek-2026-12-03.json (1 kayıt).'), findsOneWidget);
    final json = utf8.decode(backup.saved['techpulse-yedek-2026-12-03.json']!);

    await tester.runAsync(() async {
      await tester.tap(find.text('PDF Oluştur'));
      await Future<void>.delayed(const Duration(milliseconds: 600));
    });
    await settle(tester);
    expect(find.text('PDF arşivi hazırlandı: techpulse-notlar-2026-12-03.pdf (1 kayıt).'), findsOneWidget);

    backup.toPick = utf8.encode('{"foo": 1}');
    await tapText(tester, 'Yedek Dosyası Seç ve Geri Yükle (.json)');
    expect(find.text('Geçersiz yedek dosyası. Lütfen TechPulse JSON yedeği seçin.'), findsOneWidget);

    backup.toPick = utf8.encode(json);
    await tapText(tester, 'Yedek Dosyası Seç ve Geri Yükle (.json)');
    expect(find.text('Yedek başarıyla geri yüklendi (1 kayıt).'), findsOneWidget);

    await tapText(tester, 'Önbelleği Temizle');
    expect(find.text('Önbellek temizlendi.'), findsOneWidget);
  });

  testWidgets('hakkında: sürüm ve tanıtımı tekrar görme (tercihler mevcut değerlerle gelir)', (tester) async {
    await start(
      tester,
      prefs: {
        PrefKeys.interests: <String>['ai', 'mobile'],
      },
    );
    await tapText(tester, 'Ayarlar', last: true);
    expect(find.text('TechPulse v5.4.0 ›'), findsOneWidget);
    await tapText(tester, 'Hakkında');
    expect(find.text('Sürüm 5.4.0 · yerel derleme'), findsOneWidget);
    await tapText(tester, 'Başlangıç Tanıtımını Tekrar Gör');
    expect(find.text('Hesap yok, bulut takibi yok. Her şey cihazınızda.'), findsOneWidget);
    await tapText(tester, 'Anladım');
    await tapText(tester, 'Kaydet ve Başla');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList(PrefKeys.interests), ['ai', 'mobile']);
    expect(find.byType(PreferencesScreen), findsNothing);
  });

  testWidgets(
    'kendi alanı: Ayarlar’dan + ile önerilerden ve yazarak eklenir; akışta, Keşfet’te ve sayfasında görünür',
    (tester) async {
      await start(
        tester,
        prefs: {
          PrefKeys.interests: <String>['ai'],
        },
      );
      await tapText(tester, 'Ayarlar', last: true);
      await tapText(tester, 'İlgilendiğiniz Alanlar');
      await tapText(tester, 'Kendi alanını ekle');
      final picker = find.byType(TopicPicker);
      expect(picker, findsOneWidget);
      // Yazmadan önce öneriler gruplar hâlinde görünür; seçili alana (Yapay Zeka) yakın öneriler en üstte.
      expect(find.descendant(of: picker, matching: find.text('SEÇTİĞİNİZ ALANLARA GÖRE')), findsOneWidget);
      expect(find.descendant(of: picker, matching: find.text('PROGRAMLAMA DİLLERİ')), findsOneWidget);
      // Yazılan kelime eklenir.
      await tester.enterText(find.descendant(of: picker, matching: find.byType(TextField)), 'Databricks');
      await settle(tester);
      expect(find.text('Son bir ayda 2 haber'), findsOneWidget);
      await tapText(tester, '“Databricks” ekle');
      // Yazarken öneriler süzülür; öneriden de eklenir.
      await tester.enterText(find.descendant(of: picker, matching: find.byType(TextField)), 'mongo');
      await settle(tester);
      await tapCentered(tester, find.descendant(of: picker, matching: find.text('NoSQL')).first);
      await tapText(tester, 'Tamam · 2 alan');
      expect(find.byType(TopicPicker), findsNothing);
      expect(find.byType(CustomAreaChip), findsNWidgets(2));
      await tapText(tester, 'Seçimi Kaydet');
      expect(find.text('Yapay Zeka, Databricks, NoSQL'), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(readCustomAreas(prefs).map((a) => a.label), ['Databricks', 'NoSQL']);

      // "Sizin İçin": Yapay Zeka haberleri ve Databricks haberleri.
      await tapText(tester, 'Akış', last: true);
      final databricks = items.where((n) => (n.titleTr ?? '').contains('Databricks')).map((n) => n.id).toSet();
      expect(databricks, hasLength(2));
      final feed = tester.widgetList<NewsCard>(find.byType(NewsCard)).map((c) => c.item).toList();
      expect(feed.every((n) => n.area == Area.ai || databricks.contains(n.id)), isTrue);

      // Keşfet: kendi alanı kartı, sayfası ve kaldırma.
      await tapText(tester, 'Keşfet', last: true);
      await tapText(tester, 'Databricks');
      expect(find.byType(CustomTopicHub), findsOneWidget);
      expect(await hubCardIds(tester), databricks);
      await tester.drag(find.byType(CustomScrollView).last, const Offset(0, 3000));
      await settle(tester);
      await tapText(tester, 'Alanı kaldır');
      expect(find.text('“Databricks” alanlarınızdan kaldırıldı.'), findsOneWidget);
      expect(find.byType(CustomTopicHub), findsNothing);
      expect(readCustomAreas(prefs).map((a) => a.label), ['NoSQL']);
    },
  );

  testWidgets('ilk açılış: yalnızca kendi alanı eklenerek de başlanabilir', (tester) async {
    await start(tester, onboarded: false);
    await tapText(tester, 'Anladım');
    await tapText(tester, 'Kendi alanını ekle');
    await tester.enterText(find.descendant(of: find.byType(TopicPicker), matching: find.byType(TextField)), 'Steam');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    await tapText(tester, 'Tamam · 1 alan');
    expect(find.byType(CustomAreaChip), findsOneWidget);
    await tapText(tester, 'Kaydet ve Başla');
    expect(find.byType(PreferencesScreen), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList(PrefKeys.interests), isEmpty);
    expect(readCustomAreas(prefs).single.label, 'Steam');
    // Akışta yalnızca Steam haberleri.
    final cards = tester.widgetList<NewsCard>(find.byType(NewsCard)).map((c) => c.item).toList();
    expect(cards, isNotEmpty);
    expect(cards.every((n) => TopicMatcher(CustomArea.typed('Steam')).matches(n)), isTrue);
  });
}
