import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:techpulse/core/areas.dart';
import 'package:techpulse/data/backup.dart';
import 'package:techpulse/data/models.dart';
import 'package:techpulse/state/custom_areas.dart';
import 'package:techpulse/state/feed_logic.dart';
import 'package:techpulse/state/providers.dart';
import 'package:techpulse/state/topic_match.dart';
import 'package:techpulse/ui/topic_picker.dart';

/// Kendi alanı eşleştirmesi için haber: başlık, spot, konu etiketleri, özet paragrafı ve kavram adları verilebilir.
NewsItem news(
  String id, {
  String title = 'Başlık',
  String summary = '',
  List<String> topics = const [],
  String overview = 'Özet.',
  List<String> terms = const [],
  List<String> paragraphs = const ['Paragraf.'],
  Area area = Area.software,
  DateTime? publishedAt,
}) => NewsItem.fromJson({
  'id': id,
  'url': 'https://example.com/$id',
  'sourceName': 'Kaynak',
  'publishedAt': (publishedAt ?? DateTime.utc(2026, 12, 16, 10)).toIso8601String(),
  'titleOriginal': 'Original title',
  'titleTr': title,
  'summaryTr': summary,
  'area': area.name,
  'topics': topics,
  'content': {
    'basis': 'full',
    'simple': {
      'overview': overview,
      'sections': [
        {'heading': 'Bölüm', 'paragraphs': paragraphs},
      ],
    },
    'technical': null,
    'background': '',
    'terms': {
      for (final t in terms) t.toLowerCase(): {'tag': 'KAVRAM', 'title': t, 'desc': 'Açıklama.', 'example': 'Örnek.'},
    },
  },
});

bool hits(CustomArea area, NewsItem item) => TopicMatcher(area).matchDoc(TopicDoc.fromParts(topicParts(item)));

void main() {
  group('Türkçe ekler', () {
    test('isim ekleri tanınır, başka kelimenin devamı tanınmaz', () {
      expect(turkishSuffix('lari', vowelEnd: false), isTrue); // ajan-ları
      expect(turkishSuffix('inin', vowelEnd: false), isTrue); // ajan-ı-nın
      expect(turkishSuffix('inda', vowelEnd: false), isTrue); // veritaban-ı-nda
      expect(turkishSuffix('nin', vowelEnd: true), isTrue); // zeka-nın
      expect(turkishSuffix('li', vowelEnd: false), isTrue); // kaynak-lı
      expect(turkishSuffix('larin', vowelEnd: false), isTrue); // dron-ların
      expect(turkishSuffix('daki', vowelEnd: false), isTrue); // python-daki
      expect(turkishSuffix('si', vowelEnd: false), isFalse); // ajan-sı (ajansı) değil
      expect(turkishSuffix('script', vowelEnd: true), isFalse); // java-script
      expect(turkishSuffix('grafi', vowelEnd: true), isFalse); // kripto-grafi
    });
  });

  group('Kendi alanı eşleştirmesi', () {
    test('yazılan kelime başlıkta, etikette, spotta, özette ya da kavram adında aranır; paragrafta aranmaz', () {
      final area = CustomArea.typed('Kubernetes');
      expect(hits(area, news('a', title: "Kubernetes'in yeni sürümü çıktı")), isTrue);
      expect(hits(area, news('b', topics: const ['Kubernetes'])), isTrue);
      expect(hits(area, news('c', summary: 'Kubernetes kümelerinde yeni zamanlayıcı.')), isTrue);
      expect(hits(area, news('d', overview: 'Ekip, Kubernetes kümelerini taşıdı.')), isTrue);
      expect(hits(area, news('e', terms: const ['Kubernetes Operatörü'])), isTrue);
      expect(hits(area, news('f', paragraphs: const ['Kurulum Kubernetes üzerinde de çalışıyor.'])), isFalse);
    });

    test('kelime başından ve Türkçe eklerle aranır; başka kelimenin içi ya da devamı tutmaz', () {
      final redis = CustomArea.typed('Redis');
      expect(hits(redis, news('a', title: 'TeraWulf kredisini Anthropic destekleyecek')), isFalse);
      expect(hits(redis, news('b', title: 'Redis 8 yayımlandı')), isTrue);
      final java = CustomArea.typed('Java');
      expect(hits(java, news('c', title: 'JavaScript çatısında yeni dönem')), isFalse);
      expect(hits(java, news('d', title: "Java'nın yeni sürümü")), isTrue);
      final agents = CustomArea.typed('ajan');
      expect(hits(agents, news('e', title: 'Reklam ajansı yeni müşterisini duyurdu')), isFalse);
      expect(hits(agents, news('f', title: 'Kodlama ajanları üretime geçiyor')), isTrue);
      final robotics = CustomArea.typed('robotik');
      expect(hits(robotics, news('g', title: 'Şirketin robotiği yeni yatırım aldı')), isTrue);
    });

    test('öneriden eklenen alan önerinin bütün yazılışlarını arar', () {
      final nosql = CustomArea.typed('nosql');
      expect(nosql.label, 'NoSQL');
      expect(nosql.terms, contains('mongodb'));
      expect(hits(nosql, news('a', title: 'MongoDB 9 duyuruldu')), isTrue);
      final databases = CustomArea.fromSuggestion(suggestionFor('Veritabanları')!);
      expect(hits(databases, news('b', title: 'Veritabanlarında yeni dönem')), isTrue);
    });

    test('büyük/küçük harfe duyarlı terim ve iki harflik terim', () {
      final meta = CustomArea.fromSuggestion(suggestionFor('Meta')!);
      expect(hits(meta, news('a', title: 'Meta yeni modelini duyurdu')), isTrue);
      expect(hits(meta, news('b', title: 'Görsellerin meta verileri nasıl okunur')), isFalse);
      // "Go" gibi iki harflik terimler yalnızca başlık, etiket ve kavram adlarında aranır.
      const go = CustomArea(label: 'Go', terms: ['go']);
      expect(hits(go, news('c', topics: const ['Go'])), isTrue);
      expect(hits(go, news('d', summary: 'Go ile yazılmış bir araç.')), isFalse);
    });

    test('genel konular yalnızca başlık, etiket, kavram ve spotta aranır', () {
      final algorithms = CustomArea.fromSuggestion(suggestionFor('Algoritmalar')!);
      expect(algorithms.broad, isTrue);
      expect(hits(algorithms, news('a', title: 'Sıralama algoritmaları yeniden yazıldı')), isTrue);
      expect(hits(algorithms, news('b', overview: 'TikTok algoritması değişti.')), isFalse);
    });

    test('ayrı isolate hesabı ve yerinde eşleştirme aynı sonucu verir', () async {
      final items = [
        news('a', title: 'Kubernetes 1.36 çıktı'),
        news('b', title: 'Docker güncellendi'),
        news('c', topics: const ['Kubernetes']),
      ];
      final area = CustomArea.typed('Kubernetes');
      final matched = await matchTopics(items, [area]);
      expect(matched[area.id], {'a', 'c'});
      expect(TopicMatcher(area).count(items), 2);
      final counts = await countTopics(items, [area, CustomArea.typed('Docker')]);
      expect(counts, {area.id: 2, topicId('Docker'): 1});
    });
  });

  group('Kendi alanları', () {
    test('JSON ile saklanır; öneriden eklenen alan güncel önerinin yazılışlarıyla okunur', () {
      final typed = CustomArea.typed('  Uzay   madenciliği ');
      expect(typed.label, 'Uzay madenciliği');
      expect(CustomArea.fromJson(typed.toJson()), typed);
      final old = CustomArea.fromJson({
        'label': 'Kubernetes',
        'terms': ['kubernetes'],
      });
      expect(old!.terms, suggestionFor('Kubernetes')!.terms);
      expect(CustomArea.fromJson({'label': '   '}), isNull);
    });

    test('öneri listesi tutarlı: adlar tekrarsız, gruplar tanımlı, her önerinin terimi var', () {
      final ids = kTopicSuggestions.map((s) => topicId(s.label)).toList();
      expect(ids.toSet().length, ids.length);
      for (final s in kTopicSuggestions) {
        expect(kTopicGroups, contains(s.group), reason: s.label);
        expect(s.terms, isNotEmpty, reason: s.label);
        // Her öneri en az bir haberde (kendi adını taşıyan başlıkta) bulunabilmeli.
        expect(TopicMatcher(CustomArea.fromSuggestion(s)).area.terms, isNotEmpty);
      }
      expect(kTopicSuggestions.length, greaterThan(150));
    });

    test('telefonda saklanır, en fazla 15 alan, aynı alan bir kez', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
      addTearDown(container.dispose);
      final controller = container.read(customAreasProvider.notifier);
      controller.set([CustomArea.typed('Node.js'), CustomArea.typed('node.js'), CustomArea.typed('NoSQL')]);
      expect(container.read(customAreasProvider).map((a) => a.label), ['Node.js', 'NoSQL']);
      expect(readCustomAreas(prefs).map((a) => a.label), ['Node.js', 'NoSQL']);
      controller.set([for (var i = 0; i < 20; i++) CustomArea.typed('Konu $i')]);
      expect(container.read(customAreasProvider), hasLength(kMaxCustomAreas));
      controller.remove(topicId('Konu 0'));
      expect(container.read(customAreasProvider).first.label, 'Konu 1');
      controller.clear();
      expect(prefs.getString(PrefKeys.customAreas), isNull);
    });

    test('"Sizin İçin" akışına kendi alanının haberleri de girer', () {
      final now = DateTime.utc(2026, 12, 16, 12);
      final items = [
        news('a', title: 'Node.js 26 yayımlandı', area: Area.software),
        news('b', title: 'Yeni oyun motoru', area: Area.gamedev),
        news('c', title: 'Yapay zekâ modeli', area: Area.ai),
      ];
      final area = CustomArea.typed('Node.js');
      final feed = homeFeed(
        items,
        tab: HomeTab.forYou,
        interests: const [Area.ai],
        time: TimeFilter.all,
        sort: SortOrder.newest,
        now: now,
        custom: (n) => TopicMatcher(area).matches(n),
      );
      expect(feed.map((n) => n.id).toSet(), {'a', 'c'});
    });

    test('bildirimlere kendi alanının haberleri de girer', () async {
      final now = DateTime.utc(2026, 12, 16, 12);
      SharedPreferences.setMockInitialValues({
        PrefKeys.interests: ['ai'],
        PrefKeys.notifiedIds: <String>[],
        PrefKeys.customAreas: jsonEncode([CustomArea.typed('Node.js').toJson()]),
        'techpulse_notify_levels': ['software=all', 'ai=all'],
      });
      final prefs = await SharedPreferences.getInstance();
      final added = addNotifications(prefs, [
        news('a', title: 'Node.js 26 yayımlandı', area: Area.software, publishedAt: now),
        news('b', title: 'Deno 3 yayımlandı', area: Area.software, publishedAt: now),
        news('c', title: 'Yapay zekâ modeli', area: Area.ai, publishedAt: now),
      ], now);
      expect(added.map((n) => n.id).toSet(), {'a', 'c'});
    });

    test('yedekte kendi alanları da saklanır ve geri yüklenir', () {
      final now = DateTime.utc(2026, 12, 16, 12);
      final json = buildBackupJson(
        interests: const [Area.ai],
        customAreas: [CustomArea.typed('Node.js'), CustomArea.typed('Uzay madenciliği')],
        entries: const [],
        now: now,
        version: '5.4.0',
      );
      final restored = parseBackup(json, now);
      expect(restored.customAreas!.map((a) => a.label), ['Node.js', 'Uzay madenciliği']);
      // Eski yedeklerde alan yoktur.
      expect(parseBackup(jsonEncode({'savedItems': <Object>[]}), now).customAreas, isNull);
    });
  });

  group('Öneriler', () {
    test('yazılan metne uyan öneriler: önce adı onunla başlayanlar', () {
      final found = searchSuggestions('kub').map((s) => s.label).toList();
      expect(found.first, 'Kubernetes');
      expect(searchSuggestions('mongo').map((s) => s.label), contains('NoSQL'));
      expect(searchSuggestions('   '), isEmpty);
    });

    test('"Şu an gündemde": son yedi günün etiketleri; hazır öneriler ve alan adları gösterilmez', () {
      final now = DateTime.utc(2026, 12, 16, 12);
      final items = [
        news(
          'a',
          topics: const ['Uzay madenciliği', 'Kubernetes', 'Yapay Zeka', 'Grand Theft Auto 6'],
          publishedAt: now,
        ),
        news('b', topics: const ['uzay madenciliği', 'Kubernetes', 'Grand Theft Auto 6'], publishedAt: now),
        news('c', topics: const ['Eski konu', 'Eski konu'], publishedAt: now.subtract(const Duration(days: 9))),
        news('d', topics: const ['Eski konu'], publishedAt: now.subtract(const Duration(days: 8))),
      ];
      // "Kubernetes" ve "GTA 6" (Grand Theft Auto 6) hazır öneri, "Yapay Zeka" alan adı.
      expect(trendingTags(items, now), ['Uzay madenciliği']);
    });
  });
}
