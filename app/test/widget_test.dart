import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:techpulse/data/local_store.dart';
import 'package:techpulse/state/providers.dart';
import 'package:techpulse/ui/detail/rich_paragraph.dart';
import 'package:techpulse/ui/home/news_card.dart';
import 'package:techpulse/ui/widgets/common.dart';

import 'helpers.dart';

void main() {
  setUpAll(initTestLocale);

  final items = parseNews(fixture('news.json')).items.where((n) => n.readable).toList();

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

  Future<void> openFirstCard(WidgetTester tester) async {
    await tester.tap(find.byType(NewsCard).first);
    await settle(tester);
  }

  testWidgets('ilk açılışta tanıtım gösterilir, "Başla" ile akışa geçilir', (tester) async {
    await start(tester, onboarded: false);
    expect(find.text('Teknoloji Dünyasının Nabzı Burada'), findsOneWidget);
    expect(find.text('Hesap yok, bulut takibi yok. Her şey cihazınızda.'), findsOneWidget);
    expect(find.text('Satır Arası Not ve Kişisel Arşiv'), findsOneWidget);
    await tapText(tester, 'Başla');
    expect(find.text('Teknoloji Dünyasının Nabzı Burada'), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(PrefKeys.onboardingSeen), '1');
    expect(find.text('İyi günler'), findsOneWidget);
  });

  testWidgets('akış: selam, alt yazı ve Sizin İçin / Tümü', (tester) async {
    await start(tester);
    final forYou = items.where((n) => const ['ai', 'security', 'software'].contains(n.area?.name)).length;
    expect(find.text('Seçili alanlarınızda $forYou güncel gelişme var'), findsOneWidget);
    await tapText(tester, 'Tümü');
    expect(find.text('Tüm alanlarda ${items.length} güncel gelişme listeleniyor'), findsOneWidget);
    expect(find.byType(NewsCard), findsWidgets);
  });

  testWidgets('ilgi alanı yoksa Sizin İçin boş mesaj gösterir', (tester) async {
    await start(tester, prefs: {PrefKeys.interests: <String>[]});
    expect(find.text('Henüz ilgi alanı seçilmedi'), findsOneWidget);
    expect(find.textContaining('Henüz ilgi alanı seçmediniz.'), findsOneWidget);
  });

  testWidgets('logoya dokununca akış yenilenir', (tester) async {
    await start(tester);
    await tester.tap(find.byType(PulseMark));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Akış güncelleniyor...'), findsOneWidget);
    await settle(tester, frames: 10);
    expect(find.text('En üste dönüldü ve akış güncellendi.'), findsOneWidget);
    await settle(tester, frames: 30);
    expect(find.text('En üste dönüldü ve akış güncellendi.'), findsNothing);
  });

  testWidgets('internet yokken ilk açılışta anlaşılır mesaj', (tester) async {
    await start(tester, source: FakeSource(allFixtures(), offline: true));
    expect(find.textContaining('Akış yüklenemedi.'), findsOneWidget);
  });

  testWidgets('akış filtresi: zaman ve sıralama uygulanır, nokta görünür', (tester) async {
    await start(tester);
    await tester.tap(find.byType(IconBoxButton).first);
    await settle(tester);
    expect(find.text('Akış Filtresi'), findsOneWidget);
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
    await tapText(tester, 'Kapat', last: true);
    expect(find.byType(NewsCard), findsWidgets);
  });

  testWidgets('detay: Özet, Temel/Teknik, kavram kartı, orijinal başlık', (tester) async {
    await start(tester);
    await openFirstCard(tester);
    expect(find.text('Özet'), findsOneWidget);
    expect(find.text('Geri'), findsOneWidget);

    // Kavram kartı
    await tapCentered(tester, find.byType(TermChip).first);
    expect(find.text('Pratikte Ne İşe Yarar?'), findsOneWidget);
    await tester.tapAt(const Offset(196, 60));
    await settle(tester);
    expect(find.text('Pratikte Ne İşe Yarar?'), findsNothing);

    await tester.scrollUntilVisible(
      find.text('Orijinal haberi kaynağından incele →'),
      400,
      scrollable: find.byType(Scrollable).last,
    );
    await settle(tester);
    expect(find.text('OLAYIN ARKA PLANI'), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView).last, const Offset(0, 6000));
    await settle(tester);
    await tapText(tester, 'Teknik');
    expect(find.text('Özet'), findsOneWidget);

    await tapText(tester, 'Geri');
    expect(find.byType(NewsCard), findsWidgets);
  });

  testWidgets('orijinal başlık ayarı kapalıysa detayda görünmez', (tester) async {
    final item = items.first;
    await start(tester, prefs: {PrefKeys.originalTitle: false});
    await openFirstCard(tester);
    expect(find.text(item.titleOriginal), findsNothing);
  });

  testWidgets('kaydet → not → kaydedilenlerde not ve paragraf notu; arama ve silme', (tester) async {
    await start(tester);
    await openFirstCard(tester);
    await tapText(tester, 'Kaydet');
    expect(find.text('Kaydedildi — Çalışma Notu Ekle'), findsOneWidget);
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

  testWidgets('keşfet: arama alanları süzer; alan sayfası ve sekmeleri', (tester) async {
    await start(tester);
    await tapText(tester, 'Keşfet', last: true);
    expect(find.text('Bu Hafta Ne Değişti?'), findsOneWidget);
    expect(find.text('ALANLAR'), findsOneWidget);
    await tapText(tester, 'Göster ›');
    expect(find.text('Gizle ‹'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'bulut');
    await settle(tester);
    expect(find.text('Bulut & DevOps'), findsWidgets);
    expect(find.text('Oyun Geliştirme'), findsNothing);
    await tester.enterText(find.byType(TextField).first, '');
    await settle(tester);

    await tapText(tester, 'Oyun Geliştirme');
    expect(find.text('Motorlar'), findsOneWidget);
    expect(find.textContaining('Unity, Unreal ve Godot sürümleri'), findsOneWidget);
    await tapText(tester, 'Mobil Oyun');
    expect(find.textContaining('Hibrit gelir modelleri'), findsOneWidget);
    await tapText(tester, 'Keşfet');
    expect(find.text('ALANLAR'), findsOneWidget);
  });

  testWidgets('gündemdeki konuya dokununca alan sayfası o sekmeyle açılır', (tester) async {
    await start(tester);
    await tapText(tester, 'Keşfet', last: true);
    await tapCentered(tester, find.textContaining('#1').first);
    expect(find.textContaining(':'), findsWidgets);
    expect(find.byType(Press), findsWidgets);
  });

  testWidgets('bildirimler: okunmamışlar, dokununca haber açılır, okunanlar silinir', (tester) async {
    await start(tester, prefs: {PrefKeys.interests: <String>[]});
    await tester.tap(find.byType(IconBoxButton).at(1));
    await settle(tester);
    expect(find.text('Bildirimler'), findsOneWidget);
    expect(find.text('En fazla 50 kayıt tutulur • Dokunarak okundu yapın'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    final stored = jsonDecode(prefs.getString(PrefKeys.notifications)!) as List<dynamic>;
    expect(stored, isNotEmpty);
    final title = (stored.first as Map<String, dynamic>)['title'] as String;
    await tester.tap(find.text(title).last);
    await settle(tester);
    expect(find.text('Geri'), findsOneWidget);
    await tapText(tester, 'Geri');
    await tester.tap(find.byType(IconBoxButton).at(1));
    await settle(tester);
    await tapText(tester, 'Okunanları sil');
    expect(find.text(title), findsNothing);
  });

  testWidgets('ayarlar: isim, alanlar, tema, yazı boyutu ve tüm verileri sil', (tester) async {
    await start(tester);
    await tapText(tester, 'Ayarlar', last: true);
    await tester.enterText(find.byType(TextField).first, '  Esma   Nur ');
    await settle(tester);
    await tapText(tester, 'Kaydet');
    expect(find.text('İsminiz kaydedildi: Esma Nur'), findsOneWidget);
    expect(find.text('8 / 42 karakter'), findsOneWidget);

    await tapText(tester, 'İlgilendiğiniz Alanlar');
    await tapText(tester, 'Tümünü seç');
    await tapText(tester, 'Seçimi Kaydet');
    expect(find.text('Tüm alanlar (8)'), findsOneWidget);

    await tapText(tester, 'Karanlık');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(PrefKeys.theme), 'dark');

    await tapText(tester, 'Yazı boyutu');
    await tapText(tester, 'Büyük');
    await tapText(tester, 'Kapat', last: true);
    expect(find.text('Büyük ›'), findsOneWidget);

    await tapText(tester, 'Tüm verileri sil');
    await tapText(tester, 'Evet, Tüm Verileri Sil');
    expect(find.text('Tüm kayıtlar, notlar ve tercihler sıfırlandı.'), findsOneWidget);
    expect(find.text('Normal ›'), findsOneWidget);
    expect(find.text('Yapay Zekâ, Siber Güvenlik, Web & Yazılım'), findsOneWidget);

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

  testWidgets('hakkında: sürüm ve tanıtımı tekrar görme', (tester) async {
    await start(tester);
    await tapText(tester, 'Ayarlar', last: true);
    expect(find.text('TechPulse v4.0.0 ›'), findsOneWidget);
    await tapText(tester, 'Hakkında');
    expect(find.text('Sürüm 4.0.0'), findsOneWidget);
    await tapText(tester, 'Başlangıç Tanıtımını Tekrar Gör');
    expect(find.text('Teknoloji Dünyasının Nabzı Burada'), findsOneWidget);
  });
}
