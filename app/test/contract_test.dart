// Sözleşme testi: uygulama, veri hattının (pipeline/) gerçekten ürettiği yayını kayıpsız okuyabiliyor mu?
//
// Örnek yayın, bu depodaki veri hattı koduyla üretilir (pipeline/test/contract.ts): CI'da `flutter test`ten önce
// `node ../pipeline/test/contract.ts build/contract` çalışır. Veri hattında şema değişip uygulama güncellenmezse
// (ör. bir alanın adı ya da türü değişirse) haberler uygulamada sessizce kaybolacağına bu test kırılır.
// Yerelde denemek için önce aynı komutu çalıştırın; klasör yoksa test yerelde atlanır, CI'da ise hata verir.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:techpulse/data/cve.dart';
import 'package:techpulse/data/models.dart';
import 'package:techpulse/state/providers.dart';

void main() {
  final root = Directory(Platform.environment['CONTRACT_DIR'] ?? 'build/contract');
  final available = Directory('${root.path}/v1').existsSync();
  final inCi = Platform.environment['CI'] == 'true';

  String body(String path) => File('${root.path}/v1/$path').readAsStringSync();
  List<dynamic> rawItems(String path) => (jsonDecode(body(path)) as Map<String, dynamic>)['items'] as List<dynamic>;

  test('örnek yayın üretilmiş (CI\'da zorunlu)', () {
    expect(
      available || !inCi,
      isTrue,
      reason: 'CI\'da önce "node ../pipeline/test/contract.ts build/contract" çalışmalı (${root.path}/v1 yok).',
    );
  });

  group('veri hattı sözleşmesi', () {
    test('akıştaki (news.json) bütün haberler okunur ve yazılmış metinleri açılır', () {
      final raw = rawItems('news.json');
      final feed = parseNews(body('news.json'));
      expect(raw, isNotEmpty);
      expect(feed.items.length, raw.length, reason: 'uygulama bazı haberleri okuyamadı (atlandı)');
      expect(feed.generatedAt, isNotNull);
      for (final (i, item) in feed.items.indexed) {
        final source = raw[i] as Map<String, dynamic>;
        expect(item.id, source['id']);
        if (source['content'] != null && source['hidden'] != true && source['area'] != null) {
          expect(item.readable, isTrue, reason: '${item.id}: yazılmış haber uygulamada okunamıyor');
        }
      }
      expect(feed.items.where((n) => n.readable), isNotEmpty);
    });

    test('haftalık özet (weekly.json) okunur', () {
      expect(() => Weekly.parse(body('weekly.json')), returnsNormally);
    });

    test('güvenlik açığı bülteni (cves.json) okunur ve bülten metni açılır', () {
      final raw = rawItems('cves.json');
      final cves = CveInfo.parse(body('cves.json'));
      expect(raw, isNotEmpty);
      expect(cves.length, raw.length, reason: 'uygulama bazı açıkları okuyamadı (atlandı)');
      for (final c in cves) {
        expect(c.name, isNot(c.id), reason: '${c.id}: Türkçe açık adı yok');
        expect(c.intro, contains('tarafından'), reason: '${c.id}: bülten girişi yok');
        expect(c.actions, isNotEmpty, reason: '${c.id}: önerilen önlem yok');
      }
    });

    test('arşiv kartları (archive/cards.json) okunur', () {
      final raw = rawItems('archive/cards.json');
      expect(parseNews(body('archive/cards.json')).items.length, raw.length);
    });

    test('30 günlük arşivdeki her haber, dizinde gösterilen gün dosyasından açılır', () {
      final index = jsonDecode(body('archive/index.json')) as Map<String, dynamic>;
      final ids = index['ids'] as Map<String, dynamic>;
      expect(ids, isNotEmpty);
      for (final entry in ids.entries) {
        final day = entry.value as String;
        expect(RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(day), isTrue, reason: 'gün biçimi: $day');
        final match = rawItems('archive/$day.json').cast<Map<String, dynamic>>().where((n) => n['id'] == entry.key);
        expect(match, hasLength(1), reason: '${entry.key} $day dosyasında yok');
        expect(NewsItem.fromJson(match.single).readable, isTrue);
      }
    });

    test('bir yıllık kartlar: her ayın özeti dosyanın başında ve kartlar kayıpsız okunur', () {
      final index = jsonDecode(body('archive/months/index.json')) as Map<String, dynamic>;
      final months = index['months'] as Map<String, dynamic>;
      expect(months, isNotEmpty);
      for (final entry in months.entries) {
        final text = body('archive/months/${entry.key}.json');
        // Uygulama önbellekteki ayın güncel olup olmadığını dosyanın ilk 300 karakterindeki "hash" ile anlar.
        final head = text.substring(0, text.length.clamp(0, 300));
        expect(RegExp(r'"hash":"([0-9a-f]+)"').firstMatch(head)?.group(1), entry.value);
        expect(parseNews(text).items.length, rawItems('archive/months/${entry.key}.json').length);
      }
    });
  }, skip: available ? false : 'Örnek yayın yok (${root.path}/v1); CI\'da üretilir.');
}
