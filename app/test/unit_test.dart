import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:techpulse/core/areas.dart';
import 'package:techpulse/core/format.dart';
import 'package:techpulse/data/backup.dart';
import 'package:techpulse/data/data_source.dart';
import 'package:techpulse/data/local_store.dart';
import 'package:techpulse/data/models.dart';
import 'package:techpulse/data/repository.dart';
import 'package:techpulse/state/feed_logic.dart';
import 'package:techpulse/state/providers.dart';

import 'helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initTestLocale);

  final feed = parseNews(fixture('news.json'));
  final items = feed.items.where((n) => n.readable).toList();
  final weekly = Weekly.parse(fixture('weekly.json'));

  group('Ayrıştırma', () {
    test('haberin Temel/Teknik metni, kavramları ve arka planı okunur', () {
      final withTech = items.firstWhere((n) => n.content!.technical != null && n.content!.terms.isNotEmpty);
      final c = withTech.content!;
      expect(c.simple.overview, isNotEmpty);
      expect(c.simple.sections, isNotEmpty);
      expect(c.background, isNotEmpty);
      // Metindeki her işaretin kartı vardır.
      final keys = [
        ...c.simple.paragraphs,
        ...c.technical!.paragraphs,
      ].expand((p) => kTermMark.allMatches(p).map((m) => m.group(1)!)).toSet();
      expect(keys, isNotEmpty);
      expect(keys.every(c.terms.containsKey), isTrue);
      expect(c.terms.values.every((t) => t.tag.isNotEmpty && t.title.isNotEmpty && t.desc.isNotEmpty), isTrue);
      expect(withTech.area, isNotNull);
      expect(withTech.minutes, greaterThanOrEqualTo(1));
    });

    test('özet paragrafı 0. paragraftır; işaretler düz metne çevrilebilir', () {
      const mode = ModeText(
        overview: 'Özet [[rce|RCE]] açığı.',
        sections: [
          ContentSection(heading: 'Başlık', paragraphs: ['Birinci.', 'İkinci.']),
        ],
      );
      expect(mode.paragraphs, ['Özet [[rce|RCE]] açığı.', 'Birinci.', 'İkinci.']);
      expect(stripMarks(mode.overview), 'Özet RCE açığı.');
      expect(mode.wordCount, 5);
    });

    test('alanı ya da metni olmayan haber gösterilmez; bozuk tek kayıt atlanır', () {
      final body = jsonEncode({
        'schemaVersion': 1,
        'generatedAt': '2026-12-03T10:00:00Z',
        'items': [
          {'id': 'a', 'titleOriginal': 'Metinsiz', 'area': 'ai'},
          {
            'id': 'b',
            'titleOriginal': 'Alansız',
            'content': {
              'simple': {'overview': 'x', 'sections': []},
            },
          },
          {'titleOriginal': 'Kimliksiz'},
          'bozuk',
        ],
      });
      final parsed = parseNews(body);
      expect(parsed.items.map((n) => n.id), ['a', 'b']);
      expect(parsed.items.any((n) => n.readable), isFalse);
      expect(() => parseNews('<html>'), throwsFormatException);
    });

    test('haftalık özet ve gündem konuları okunur', () {
      expect(weekly.areas, isNotEmpty);
      expect(weekly.areas.values.every((b) => b.badge.isNotEmpty && b.detail.isNotEmpty), isTrue);
      expect(weekly.topics, isNotEmpty);
    });
  });

  group('Biçimler', () {
    test('göreli zaman, kaydedilme zamanı ve selam', () {
      final now = DateTime.utc(2026, 12, 3, 13, 30);
      expect(Fmt.ago(now.subtract(const Duration(minutes: 18)), now: now), '18 dk önce');
      expect(Fmt.ago(now.subtract(const Duration(hours: 2)), now: now), '2 sa önce');
      expect(Fmt.ago(now.subtract(const Duration(days: 1)), now: now), '1 gün önce');
      expect(Fmt.savedAgo(now.subtract(const Duration(minutes: 5)), now: now), 'AZ ÖNCE');
      expect(Fmt.savedAgo(now.subtract(const Duration(hours: 5)), now: now), '5 SAAT ÖNCE');
      expect(Fmt.savedAgo(now.subtract(const Duration(days: 1)), now: now), '1 GÜN ÖNCE');
      expect(Fmt.greeting(DateTime(2026, 1, 1, 6)), 'Günaydın');
      expect(Fmt.greeting(DateTime(2026, 1, 1, 12)), 'İyi günler');
      expect(Fmt.greeting(DateTime(2026, 1, 1, 18)), 'İyi akşamlar');
      expect(Fmt.greeting(DateTime(2026, 1, 1, 23)), 'İyi geceler');
      expect(Fmt.greeting(DateTime(2026, 1, 1, 5)), 'İyi geceler');
    });

    test('Türkçe büyük/küçük harf, boyut ve kelime sayısı', () {
      expect(Fmt.upper('Siber Güvenlik'), 'SİBER GÜVENLİK');
      expect(Fmt.upper('Yapay Zekâ'), 'YAPAY ZEKÂ');
      expect(Fmt.lower('İSTANBUL Işık'), 'istanbul ışık');
      expect(Fmt.mb(2516582), '2,4');
      expect(Fmt.words('  bir  iki\nüç '), 3);
      expect(Fmt.words(''), 0);
    });
  });

  group('Akış mantığı', () {
    final now = testNow;

    test('Sizin İçin yalnızca seçili alanlar, Tümü hepsi', () {
      final forYou = homeFeed(
        items,
        tab: HomeTab.forYou,
        interests: [Area.ai],
        time: TimeFilter.all,
        sort: SortOrder.newest,
        now: now,
      );
      expect(forYou, isNotEmpty);
      expect(forYou.every((n) => n.area == Area.ai), isTrue);
      final all = homeFeed(
        items,
        tab: HomeTab.all,
        interests: [Area.ai],
        time: TimeFilter.all,
        sort: SortOrder.newest,
        now: now,
      );
      expect(all.length, items.length);
      expect(
        homeFeed(
          items,
          tab: HomeTab.forYou,
          interests: const [],
          time: TimeFilter.all,
          sort: SortOrder.newest,
          now: now,
        ),
        isEmpty,
      );
    });

    test('zaman filtresi ve sıralama', () {
      final day = homeFeed(
        items,
        tab: HomeTab.all,
        interests: const [],
        time: TimeFilter.day,
        sort: SortOrder.newest,
        now: now,
      );
      expect(day.every((n) => now.difference(n.publishedAt).inHours <= 24), isTrue);
      final newest = sortItems(items, SortOrder.newest, now);
      final oldest = sortItems(items, SortOrder.oldest, now);
      expect(newest.first.publishedAt.isAfter(newest.last.publishedAt), isTrue);
      expect(oldest.first.id, newest.last.id);
      final rec = sortItems(items, SortOrder.recommended, now);
      expect(rec.toSet(), items.toSet());
    });

    test('popüler haberler ve gündemdeki konular', () {
      final pop = popular(items, now);
      expect(pop, isNotEmpty);
      expect(pop.toSet().difference(items.toSet()), isEmpty);
      expect(pop.every((n) => now.difference(n.publishedAt).inHours < 72), isTrue);
      final topics = trendingTopics(items, weekly, now);
      expect(topics, isNotEmpty);
      for (var i = 1; i < topics.length; i++) {
        expect(topics[i - 1].count, greaterThanOrEqualTo(topics[i].count));
      }
      for (final topic in topics) {
        expect(areaOfSubtopic(topic.name), topic.area);
        expect(topic.summary, isNotEmpty);
      }
    });

    test('alan sayfası yalnızca alanın o alt başlığındaki haberleri gösterir', () {
      final topic = trendingTopics(items, weekly, now).first;
      final list = hubItems(
        items,
        area: topic.area,
        subtopic: topic.name,
        time: TimeFilter.all,
        sort: SortOrder.recommended,
        now: now,
      );
      expect(list.length, topic.count);
      expect(list.every((n) => n.area == topic.area && n.subtopic == topic.name), isTrue);
    });
  });

  group('Kaydedilenler, bildirimler ve yedek', () {
    late ProviderContainer container;

    Future<void> setUpContainer([Map<String, Object> prefs = const {}]) async {
      SharedPreferences.setMockInitialValues(prefs);
      final p = await SharedPreferences.getInstance();
      container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(p),
          localStoreProvider.overrideWithValue(MemoryStore()),
          clockProvider.overrideWithValue(() => testNow),
        ],
      );
      addTearDown(container.dispose);
      await container.read(savedProvider.future);
    }

    test('kaydedilen haber notlarıyla saklanır, eski biçim de okunur', () async {
      await setUpContainer();
      final saved = container.read(savedProvider.notifier);
      final item = items.first;
      await saved.save(item);
      await saved.setNote(item.id, '  Not  ');
      await saved.setParaComment(item.id, SavedEntry.paraKey(ReadingMode.technical, 2), 'Paragraf notu');
      await saved.setParaComment(item.id, SavedEntry.paraKey(ReadingMode.simple, 0), 'Silinecek');
      await saved.setParaComment(item.id, SavedEntry.paraKey(ReadingMode.simple, 0), '');
      final entry = container.read(savedListProvider).single;
      expect(entry.note, 'Not');
      expect(entry.paraComments, {'technical:2': 'Paragraf notu'});

      final record = SavedEntry.fromRecord(entry.toRecord())!;
      expect(record.item.content!.simple.overview, item.content!.simple.overview);
      expect(record.paraComments, entry.paraComments);

      // 3. sürümde kaydın kendisi saklanıyordu.
      final legacy = BookmarkRecord(
        key: 'news:x',
        kind: BookmarkKind.news,
        payload: jsonEncode(item.toJson()),
        savedAt: testNow,
      );
      expect(SavedEntry.fromRecord(legacy)!.item.id, item.id);
      final paper = BookmarkRecord(key: 'paper:x', kind: BookmarkKind.paper, payload: '{}', savedAt: testNow);
      expect(SavedEntry.fromRecord(paper), isNull);
    });

    test('bildirimler: ilk açılışta en fazla 5, sonra yalnızca yeni gelişmeler; silinen geri gelmez', () async {
      await setUpContainer();
      final controller = container.read(notificationsProvider.notifier);
      final important = items.where((n) => (n.importance ?? 0) >= 4).toList();
      controller.sync(items, testNow);
      final first = container.read(notificationsProvider);
      expect(first.length, important.where((n) => testNow.difference(n.publishedAt).inHours < 48).take(5).length);
      expect(first.every((n) => n.unread), isTrue);

      controller.markRead(first.first.id);
      expect(container.read(notificationsProvider).first.unread, isFalse);
      controller.clearRead();
      expect(container.read(notificationsProvider).any((n) => n.id == first.first.id), isFalse);
      controller.sync(items, testNow);
      expect(container.read(notificationsProvider).any((n) => n.id == first.first.id), isFalse);
    });

    test('JSON yedeği geri yüklenir; prototip biçimindeki paragraf notları Temel sayılır', () async {
      await setUpContainer();
      final entry = SavedEntry(
        item: items[1],
        savedAt: testNow.subtract(const Duration(hours: 5)),
        note: 'Not',
        paraComments: const {'simple:1': 'P'},
      );
      final json = buildBackupJson(
        interests: const [Area.ai, Area.cloud],
        entries: [entry],
        now: testNow,
        version: '4.0.0',
      );
      final decoded = jsonDecode(json) as Map<String, dynamic>;
      expect(decoded['app'], 'TechPulse');
      expect(decoded['interests'], ['Yapay Zekâ', 'Bulut & DevOps']);
      expect((decoded['savedItems'] as List).single['savedAt'], '5 SAAT ÖNCE');

      final restored = parseBackup(json, testNow);
      expect(restored.interests, [Area.ai, Area.cloud]);
      expect(restored.entries.single.item.content, isNotNull);
      expect(restored.entries.single.savedAt, entry.savedAt);
      expect(restored.entries.single.paraComments, {'simple:1': 'P'});

      final prototype = jsonEncode({
        'app': 'TechPulse',
        'interests': ['Siber Güvenlik'],
        'savedItems': [
          {
            'id': 1,
            'articleId': 'todoist',
            'topic': 'Siber Güvenlik',
            'hoursAgo': 2,
            'title': 'Todoist',
            'note': '',
            'paraComments': {'0': 'İlk paragraf'},
          },
        ],
      });
      final fromPrototype = parseBackup(prototype, testNow);
      expect(fromPrototype.entries.single.paraComments, {'simple:0': 'İlk paragraf'});
      expect(fromPrototype.entries.single.item.area, Area.security);
      expect(() => parseBackup('{"foo":1}', testNow), throwsFormatException);
      expect(backupFileName(testNow), 'techpulse-yedek-2026-12-03.json');
      expect(pdfFileName(testNow), 'techpulse-notlar-2026-12-03.pdf');
    });

    test('PDF arşivi oluşturulur', () async {
      final entry = SavedEntry(
        item: items[0],
        savedAt: testNow,
        note: 'Kişisel not',
        paraComments: const {'technical:0': 'Çalışma notu'},
      );
      final bytes = await buildNotesPdf([entry], testNow);
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      final empty = await buildNotesPdf(const [], testNow);
      expect(empty.length, greaterThan(500));
    });

    test('ayarlar: varsayılanlar, isim sınırı ve sıfırlama', () async {
      await setUpContainer();
      final s = container.read(settingsProvider);
      expect(s.interests, Area.defaultInterests);
      expect(s.showOriginalTitle, isTrue);
      expect(s.onboardingSeen, isFalse);
      final controller = container.read(settingsProvider.notifier);
      expect(controller.setName('  Ayşe   Nur  ${'x' * 60}'), hasLength(42));
      controller.setInterests([Area.gamedev, Area.ai]);
      expect(container.read(settingsProvider).interests, [Area.ai, Area.gamedev]);
      controller.resetPreferences();
      expect(container.read(settingsProvider).name, '');
      expect(container.read(settingsProvider).interests, Area.defaultInterests);
    });
  });

  group('Önce önbellek, sonra ağ', () {
    late MemoryStore store;
    late FakeSource source;
    var now = DateTime(2026, 12, 3, 12);

    TechPulseRepository repo() => TechPulseRepository(source, store, clock: () => now);

    setUp(() {
      store = MemoryStore();
      source = FakeSource(allFixtures());
      now = DateTime(2026, 12, 3, 12);
    });

    test('önbellek yoksa ağdan gelir ve önbelleğe yazılır', () async {
      final snaps = await repo().watch(Endpoint.news, parseNews).toList();
      expect(snaps, hasLength(1));
      expect(snaps.single.fromCache, isFalse);
      expect(await store.readCache('news'), isNotNull);
      expect(await store.cacheBytes(), greaterThan(0));
    });

    test('önbellek önce, ağ sonra gelir; çok yeniyse ağa gidilmez', () async {
      await store.writeCache('news', fixture('news.json'));
      now = DateTime.now().add(const Duration(hours: 1));
      expect((await repo().watch(Endpoint.news, parseNews).toList()).map((s) => s.fromCache), [true, false]);
      now = DateTime.now();
      source.calls = 0;
      expect(await repo().watch(Endpoint.news, parseNews).toList(), hasLength(1));
      expect(source.calls, 0);
    });

    test('ağ hatasında önbellek hata bilgisiyle gösterilir; ikisi de yoksa hata', () async {
      await store.writeCache('news', fixture('news.json'));
      now = DateTime.now().add(const Duration(hours: 1));
      source.offline = true;
      final snaps = await repo().watch(Endpoint.news, parseNews).toList();
      expect(snaps.last.isOffline, isTrue);
      await store.clearCache();
      await expectLater(
        repo().watch(Endpoint.news, parseNews).toList(),
        throwsA(isA<AppException>().having((e) => e.kind, 'kind', ErrorKind.offline)),
      );
    });

    test('bozuk ağ cevabı önbelleğe yazılmaz', () async {
      source.files['weekly.json'] = '<html>hata</html>';
      await expectLater(repo().watch(Endpoint.weekly, Weekly.parse).toList(), throwsA(isA<AppException>()));
      expect(await store.readCache('weekly'), isNull);
    });
  });
}
