import 'dart:convert';
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:techpulse/core/areas.dart';
import 'package:techpulse/core/format.dart';
import 'package:techpulse/core/glossary.dart';
import 'package:techpulse/core/links.dart';
import 'package:techpulse/core/update_check.dart';
import 'package:techpulse/core/config.dart';
import 'package:techpulse/core/platform_bridge.dart';
import 'package:techpulse/core/theme.dart';
import 'package:techpulse/ui/detail/share_sheet.dart';
import 'package:techpulse/ui/explore/owasp.dart';
import 'package:techpulse/data/backup.dart';
import 'package:techpulse/data/cve.dart';
import 'package:techpulse/data/data_source.dart';
import 'package:techpulse/data/local_store.dart';
import 'package:techpulse/data/models.dart';
import 'package:techpulse/data/repository.dart';
import 'package:techpulse/state/feed_logic.dart';
import 'package:techpulse/state/search.dart';
import 'package:techpulse/state/notification_prefs.dart';
import 'package:techpulse/state/providers.dart';

import 'helpers.dart';

void main() {
  group('Yeni sürüm denetimi', () {
    test('sürüm notlarından derleme numarası okunur', () {
      expect(UpdateCheck.buildFromNotes('Derleme 45 · 2026-12-08 17:16 UTC. Telefona kurmak için'), 45);
      expect(UpdateCheck.buildFromNotes('sürüm notu'), isNull);
      expect(UpdateCheck.buildFromNotes(null), isNull);
    });

    test('yalnızca daha yeni ve ertelenmemiş derleme gösterilir', () {
      expect(UpdateCheck.newerBuild(installed: 45, latest: 46), 46);
      expect(UpdateCheck.newerBuild(installed: 45, latest: 45), isNull);
      expect(UpdateCheck.newerBuild(installed: 45, latest: 44), isNull);
      expect(UpdateCheck.newerBuild(installed: 45, latest: null), isNull);
      expect(UpdateCheck.newerBuild(installed: 0, latest: 46), isNull);
      expect(UpdateCheck.newerBuild(installed: 45, latest: 46, dismissed: 46), isNull);
      expect(UpdateCheck.newerBuild(installed: 45, latest: 47, dismissed: 46), 47);
    });

    test('yerel ve test derlemelerinde GitHub\'a sorulmaz', () async {
      SharedPreferences.setMockInitialValues({});
      expect(await UpdateCheck.check(await SharedPreferences.getInstance()), isNull);
    });

    Dio fakeGitHub(String? notes) => Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) => notes == null
              ? handler.reject(DioException(requestOptions: options, type: DioExceptionType.connectionError))
              : handler.resolve(Response(requestOptions: options, statusCode: 200, data: {'body': notes})),
        ),
      );

    test('elle denetim 6 saat sınırına ve "Sonra"ya bakmaz', () async {
      final now = DateTime(2026, 12, 8, 20);
      SharedPreferences.setMockInitialValues({
        UpdateCheck.lastCheckKey: now.subtract(const Duration(minutes: 5)).millisecondsSinceEpoch,
        UpdateCheck.dismissedKey: 46,
      });
      final prefs = await SharedPreferences.getInstance();
      final result = await UpdateCheck.checkNow(
        prefs,
        dio: fakeGitHub('Derleme 46 · 2026-12-08'),
        now: now,
        installed: 45,
      );
      expect(result.status, UpdateStatus.newer);
      expect(result.build, 46);
    });

    test('elle denetim: güncel, ağ hatası ve yerel derleme ayrı bildirilir', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      Future<UpdateStatus> status(String? notes, int installed) async =>
          (await UpdateCheck.checkNow(prefs, dio: fakeGitHub(notes), installed: installed)).status;
      expect(await status('Derleme 45', 45), UpdateStatus.upToDate);
      expect(await status(null, 45), UpdateStatus.failed);
      expect(await status('sürüm notu', 45), UpdateStatus.failed);
      expect(await status('Derleme 46', 0), UpdateStatus.localBuild);
    });

    test('APK bağlantısı son sürümün TechPulse.apk dosyasına gider', () {
      expect(
        UpdateCheck.apkDownload,
        'https://github.com/${AppConfig.repository}/releases/latest/download/TechPulse.apk',
      );
    });
  });

  group('Dış bağlantılar', () {
    test('yalnızca http ve https adresleri açılır', () {
      expect(webUri('https://example.com/a?b=1')?.host, 'example.com');
      expect(webUri(' http://example.com '), isNotNull);
      expect(webUri('HTTPS://Example.com'), isNotNull);
      for (final bad in [
        null,
        '',
        'intent://h/abc#Intent;scheme=x;end',
        'file:///data/data/com.techpulse.techpulse/databases/x.db',
        'content://sms/inbox',
        'javascript:alert(1)',
        'techpulse://h/abcdef123456',
        'https://',
        '/relative/path',
      ]) {
        expect(webUri(bad), isNull, reason: '$bad');
      }
    });
  });

  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initTestLocale);

  final feed = parseNews(fixture('news.json'));
  final items = feed.items.where((n) => n.readable).toList();
  final weekly = Weekly.parse(fixture('weekly.json'));

  group('Ayrıştırma', () {
    test('cümle ortasından bölünmüş paragraflar birleştirilir (canlı veriden örnek); liste satırlarına dokunulmaz', () {
      final section = ContentSection.fromJson({
        'heading': 'Kod bütünlüğü',
        'paragraphs': [
          'Eğer bir kod parçası güvenilir olmayan bir kaynaktan çekilmişse veya bilinen bir açık kaynak projesinin',
          'shadow copy',
          'türeviyse, otomatik güvenlik kapıları bunu yakalamalıydı.',
          'Modern ortamlarda sandbox mimarileri erişimi kısıtlar.',
          'heading_alt',
        ],
      });
      expect(section.paragraphs, [
        "Eğer bir kod parçası güvenilir olmayan bir kaynaktan çekilmişse veya bilinen bir açık kaynak projesinin 'shadow copy' türeviyse, otomatik güvenlik kapıları bunu yakalamalıydı.",
        'Modern ortamlarda sandbox mimarileri erişimi kısıtlar.',
      ]);
      const list = ['CVE Kodu: CVE-2026-1', 'Risk Seviyesi: Yüksek', '• Güncellemenin uygulanması'];
      expect(repairParagraphs(list), list);
      const cut = ['Sistemlerin bunu elle yapması gerekiyo', 'TLS bağlantı yönetimi de değişti.'];
      expect(repairParagraphs(cut), cut);
    });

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
      expect(Fmt.upper('Yapay Zeka'), 'YAPAY ZEKA');
      expect(Fmt.lower('İSTANBUL Işık'), 'istanbul ışık');
      expect(Fmt.mb(2516582), '2,4');
      expect(Fmt.words('  bir  iki\nüç '), 3);
      expect(Fmt.words(''), 0);
    });

    test('plainTr: düzeltme işaretleri ve uzun tireler sade yazıma döner', () {
      expect(plainTr('Yapay Zekâ hâlâ resmî, kâr; mahkûm'), 'Yapay Zeka hala resmi, kar; mahkum');
      expect(plainTr('ZEKÂ Î Û'), 'ZEKA İ U');
      expect(plainTr('Açık kapatıldı — yama yayımlandı'), 'Açık kapatıldı, yama yayımlandı');
      expect(plainTr('Açık kapatıldı—yama yayımlandı'), 'Açık kapatıldı, yama yayımlandı');
      expect(plainTr('Sürüm 2020–2024 arası'), 'Sürüm 2020-2024 arası');
      expect(plainTr('Sayfa 10 – 12'), 'Sayfa 10-12');
      expect(plainTr('RSA (Rivest–Shamir–Adleman)'), 'RSA (Rivest-Shamir-Adleman)');
      expect(plainTr('— Madde bir\n— Madde iki'), 'Madde bir\nMadde iki');
      expect(plainTr('Son söz —'), 'Son söz');
      expect(plainTr('Bir, — iki'), 'Bir, iki');
      expect(plainTr('Bitti. — Yeni cümle'), 'Bitti. Yeni cümle');
      expect(plainTr('(— not)'), '(not)');
      expect(plainTr('a — b — c'), 'a, b, c');
      // İşaretli kavram sözdizimi bozulmaz.
      expect(plainTr('[[zekâ|yapay zekâ]] — örnek'), '[[zeka|yapay zeka]], örnek');
      // Değişecek karakter yoksa aynı nesne döner (kopya yok).
      const clean = 'Siber güvenlik: CVE-2024-1234, 1.000 kayıt.';
      expect(identical(plainTr(clean), clean), isTrue);
      expect(plainTrOrNull(null), isNull);
      expect(plainTrOrNull('Zekâ'), 'Zeka');
    });

    test('plainTr ayrıştırmada Türkçe alanlara uygulanır; adres, kimlik ve özgün metin korunur', () {
      final item = NewsItem.fromJson({
        'id': 'x—1',
        'url': 'https://example.com/a—b',
        'sourceName': 'Medium: Yapay Zekâ',
        'titleOriginal': 'AI — news',
        'excerptOriginal': 'Original — text',
        'titleTr': 'Yapay zekâ — yeni model',
        'summaryTr': 'Özet 2025–2026',
        'area': 'ai',
        'subtopic': 'Modeller',
        'content': {
          'basis': 'full',
          'simple': {
            'overview': 'Genel bakış — kısa',
            'sections': [
              {
                'heading': 'Başlık — iki',
                'paragraphs': ['[[zekâ|Yapay zekâ]] — paragraf'],
              },
            ],
          },
          'background': 'Arka plan — hâlâ',
          'terms': {
            'zekâ': {'tag': 'YAPAY ZEKÂ', 'title': 'Zekâ', 'desc': 'Açıklama — kısa', 'example': 'Örnek', 'tr': 'zekâ'},
          },
        },
      });
      expect(item.id, 'x—1');
      expect(item.url, 'https://example.com/a—b');
      expect(item.titleOriginal, 'AI — news');
      expect(item.excerptOriginal, 'Original — text');
      expect(item.sourceName, 'Medium: Yapay Zeka');
      expect(item.titleTr, 'Yapay zeka, yeni model');
      expect(item.summaryTr, 'Özet 2025-2026');
      final content = item.content!;
      expect(content.simple.overview, 'Genel bakış, kısa');
      expect(content.simple.sections.single.heading, 'Başlık, iki');
      expect(content.simple.sections.single.paragraphs.single, '[[zeka|Yapay zeka]], paragraf');
      expect(content.background, 'Arka plan, hala');
      final term = content.terms['zeka']!;
      expect(term.tag, 'YAPAY ZEKA');
      expect(term.desc, 'Açıklama, kısa');
      expect(term.tr, 'zeka');

      final weekly = Weekly.parse(
        jsonEncode({
          'areas': {
            'ai': {'badge': 'Yapay Zekâ', 'detail': 'Bu hafta — yeni modeller'},
          },
          'topics': {'ai/Modeller': 'Model — özet'},
        }),
      );
      expect(weekly.areas[Area.ai]!.badge, 'Yapay Zeka');
      expect(weekly.areas[Area.ai]!.detail, 'Bu hafta, yeni modeller');
      expect(weekly.topicSummary(Area.ai, 'Modeller'), 'Model, özet');

      final cve = CveInfo.fromJson({
        'id': 'CVE-2026-0001',
        'publishedAt': '2026-12-01T10:00:00Z',
        'score': 9.8,
        'url': 'https://nvd.nist.gov/vuln/detail/CVE-2026-0001',
        'descriptionOriginal': 'Heap overflow — remote',
        'descriptionTr': 'Bellek taşması — uzaktan',
        'titleTr': 'Kritik açık — FortiOS',
        'summaryTr': 'Sürüm 7.0–7.4 etkilenir',
        'actionsTr': ['Yamayı kurun — hemen'],
        'bulletin': {'attackPath': 'Ağ — kimlik doğrulamasız', 'weakness': 'Bellek hâtası'},
      })!;
      expect(cve.description, 'Heap overflow — remote');
      expect(cve.descriptionTr, 'Bellek taşması, uzaktan');
      expect(cve.name, 'Kritik açık, FortiOS');
      expect(cve.intro, 'Sürüm 7.0-7.4 etkilenir');
      expect(cve.actions, ['Yamayı kurun, hemen']);
      expect(cve.attackPath, 'Ağ, kimlik doğrulamasız');
      expect(cve.weakness, 'Bellek hatası');
    });

    test('alan adı: eski (düzeltme işaretli) ve yeni ad aynı alana eşlenir', () {
      expect(Area.ai.label, 'Yapay Zeka');
      expect(Area.fromLabel('Yapay Zeka'), Area.ai);
      expect(Area.fromLabel('Yapay Zekâ'), Area.ai);
      expect(Area.fromLabel(' Siber Güvenlik '), Area.security);
      expect(Area.fromLabel('Web & Yazılım'), Area.software, reason: 'eski yedeklerde & ile yazılmış ad');
      expect(Area.fromLabel('Bulut ve DevOps'), Area.cloud);
      expect(Area.fromLabel('Bilinmeyen'), isNull);
      expect(Area.fromLabel(3), isNull);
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
        expect(isSubtopicOf(topic.area, topic.name), isTrue);
        expect(topic.summary, isNotEmpty);
      }
      // Haftalık özet "alan/alt başlık" anahtarıyla okunur.
      final store = topics.firstWhere((t) => t.area == Area.gamedev && t.name == 'Mağaza');
      expect(store.summary, weekly.topics['gamedev/Mağaza']);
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

    test(
      'bildirimler: "Tümü" seçili alanların bütün yeni haberleri; ilk açılışta en fazla 5, sonra yalnızca yeniler',
      () async {
        await setUpContainer({
          PrefKeys.interests: ['security', 'embedded'],
          NotificationPrefs.levelsKey: ['security=all', 'embedded=all'],
        });
        final controller = container.read(notificationsProvider.notifier);
        final fresh = items
            .where(
              (n) =>
                  n.readable &&
                  (n.area == Area.security || n.area == Area.embedded) &&
                  testNow.difference(n.publishedAt).inHours < 48,
            )
            .toList();
        expect(fresh.length, greaterThan(5), reason: 'test verisinde yeterli haber olmalı');
        controller.sync(items, testNow);
        final first = container.read(notificationsProvider);
        // Önem puanından bağımsız: seçili alanlardaki en yeni 5 haber.
        expect(first.length, 5);
        expect(first.every((n) => n.unread && (n.area == Area.security || n.area == Area.embedded)), isTrue);
        // İlk denetimde eklenmeyen eski haberler sonradan topluca bildirilmez.
        expect(controller.sync(items, testNow), isEmpty);

        controller.markRead(first.first.id);
        expect(container.read(notificationsProvider).first.unread, isFalse);
        controller.clearRead();
        expect(container.read(notificationsProvider).any((n) => n.id == first.first.id), isFalse);
        controller.sync(items, testNow);
        expect(container.read(notificationsProvider).any((n) => n.id == first.first.id), isFalse);
      },
    );

    test('bildirim tercihleri: varsayılan "Önemli", alan kapatılabilir, kritik açık uyarıları ayrı', () async {
      NewsItem news(String id, Area area, int importance, String kind) => NewsItem.fromJson({
        'id': id,
        'url': 'https://example.com/$id',
        'sourceName': 'Kaynak',
        'sourceKind': kind,
        'publishedAt': testNow.subtract(const Duration(hours: 1)).toUtc().toIso8601String(),
        'titleOriginal': id,
        'titleTr': 'Başlık $id',
        'summaryTr': 'Özet',
        'area': area.name,
        'importance': importance,
        'content': items.first.raw['content'],
      });
      final list = [
        news('lansman', Area.ai, 5, 'community'),
        news('haber4', Area.ai, 4, 'news'),
        news('resmi4', Area.ai, 4, 'official'),
        news('blog4', Area.ai, 4, 'community'),
        news('sira3', Area.ai, 3, 'news'),
        news('guv3', Area.security, 3, 'news'),
        news('cve-2026-1', Area.security, 4, 'official'),
      ];
      expect(list.where((n) => n.isImportant).map((n) => n.id), ['lansman', 'haber4', 'resmi4', 'cve-2026-1']);

      // Varsayılan: haberlerde "Önemli", kritik açık uyarıları açık. İlk denetim değil (sınırsız ekler).
      await setUpContainer({
        PrefKeys.interests: ['ai', 'security'],
        PrefKeys.notifiedIds: <String>[],
      });
      final controller = container.read(notificationsProvider.notifier);
      expect(controller.sync(list, testNow).map((n) => n.id).toSet(), {'lansman', 'haber4', 'resmi4', 'cve-2026-1'});

      // "Tümü"ye geçilince atlanan eski haberler topluca gelmez; yalnızca bundan sonrakiler.
      container.read(notificationPrefsProvider.notifier).setLevel(Area.ai, NotifyLevel.all);
      expect(controller.sync(list, testNow), isEmpty);
      expect(controller.sync([...list, news('yeni3', Area.ai, 3, 'community')], testNow).map((n) => n.id), ['yeni3']);

      // Alan kapalı, kritik açık uyarıları kapalı: hiçbiri gelmez; Siber Güvenlik "Tümü" ise haberleri gelir.
      final prefs = container.read(notificationPrefsProvider.notifier)
        ..setLevel(Area.ai, NotifyLevel.off)
        ..setSecurityAlerts(false)
        ..setLevel(Area.security, NotifyLevel.all);
      final later = [
        news('ai-yeni', Area.ai, 5, 'news'),
        news('cve-2026-2', Area.security, 5, 'official'),
        news('guv-yeni', Area.security, 2, 'community'),
      ];
      expect(controller.sync(later, testNow).map((n) => n.id), ['guv-yeni']);

      // Tercihler telefonda saklanır (arka plan denetimi de aynı tercihleri okur) ve sıfırlanabilir.
      final stored = NotificationPrefs.read(container.read(sharedPreferencesProvider));
      expect(stored.levelOf(Area.ai), NotifyLevel.off);
      expect(stored.levelOf(Area.security), NotifyLevel.all);
      expect(stored.levelOf(Area.cloud), NotifyLevel.important);
      expect(stored.securityAlerts, isFalse);
      prefs.reset();
      expect(NotificationPrefs.read(container.read(sharedPreferencesProvider)).levels, isEmpty);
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
      expect(decoded['interests'], ['Yapay Zeka', 'Bulut ve DevOps']);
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
      expect(s.showOriginalTitle, isFalse, reason: 'Orijinal başlık varsayılan olarak gizli');
      expect(s.onboardingSeen, isFalse);
      final controller = container.read(settingsProvider.notifier);
      expect(controller.setName('  Ayşe   Nur  ${'x' * 60}'), hasLength(42));
      controller.setInterests([Area.gamedev, Area.ai]);
      expect(container.read(settingsProvider).interests, [Area.ai, Area.gamedev]);
      controller.setShowOriginalTitle(true);
      controller.resetPreferences();
      expect(container.read(settingsProvider).name, '');
      expect(container.read(settingsProvider).interests, Area.defaultInterests);
      expect(container.read(settingsProvider).showOriginalTitle, isFalse);

      controller.savePreferences(
        interests: [Area.data, Area.security],
        name: '  Esma ',
        showOriginalTitle: true,
        font: FontScale.large,
        themeMode: ThemeMode.dark,
      );
      final saved = container.read(settingsProvider);
      expect(saved.interests, [Area.security, Area.data]);
      expect(saved.name, 'Esma');
      expect(saved.showOriginalTitle, isTrue);
      expect(saved.font, FontScale.large);
      expect(saved.themeMode, ThemeMode.dark);
      expect(saved.onboardingSeen, isTrue);
    });

    test('bildirimler: hepsi okundu ve sıralama tercihi', () async {
      await setUpContainer();
      final items = parseNews(fixture('news.json')).items;
      final added = container.read(notificationsProvider.notifier).sync(items, testNow);
      expect(added, isNotEmpty);
      expect(container.read(notificationsProvider).any((n) => n.unread), isTrue);
      container.read(notificationsProvider.notifier).markAllRead();
      expect(container.read(notificationsProvider).every((n) => !n.unread), isTrue);
      expect(container.read(notificationOrderProvider), isTrue);
      container.read(notificationOrderProvider.notifier).set(false);
      expect(container.read(notificationOrderProvider), isFalse);
    });

    test('okuma geçmişi: en yeni başta, tekrar okunan öne geçer, en fazla 20 kayıt', () async {
      await setUpContainer();
      final items = parseNews(fixture('news.json')).items.where((n) => n.readable).toList();
      final history = container.read(historyProvider.notifier);
      await container.read(historyProvider.future);
      for (final item in items.take(25)) {
        await history.add(item);
      }
      var list = container.read(historyProvider).value!;
      expect(list, hasLength(historyLimit));
      expect(list.first.item.id, items[24].id);
      await history.add(items[10]);
      list = container.read(historyProvider).value!;
      expect(list.first.item.id, items[10].id);
      expect(list.where((e) => e.item.id == items[10].id), hasLength(1));
      await history.clear();
      expect(container.read(historyProvider).value, isEmpty);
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

    test(
      'haberler, özet, arşiv kartları ve açık bülteni indirilir; kaldırılan bölümlerin eski önbelleği silinir',
      () async {
        expect(Endpoint.values.map((e) => e.path), ['news.json', 'weekly.json', 'archive/cards.json', 'cves.json']);
        await store.writeCache('news', fixture('news.json'));
        await store.writeCache('weekly', fixture('weekly.json'));
        for (final old in ['models', 'papers', 'security', 'releases', 'datasets', 'incidents', 'games']) {
          await store.writeCache(old, '{"items":[]}');
        }
        await store.pruneCache({for (final e in Endpoint.values) e.name});
        expect(await store.readCache('news'), isNotNull);
        expect(await store.readCache('weekly'), isNotNull);
        expect(await store.readCache('models'), isNull);
        expect(await store.readCache('games'), isNull);
        expect(await store.cacheBytes(), fixture('news.json').length + fixture('weekly.json').length);
      },
    );
  });

  group('Güvenlik açığı bülteni', () {
    test('uyarı bildiriminde başlık uyarı türü, metin açığın adı; haberlerde başlık, özet ve alan adı', () {
      final alert = AppNotification(
        id: 'cve-2026-30001',
        area: Area.security,
        title: 'Kritik Güvenlik Uyarısı | Adobe ColdFusion uzaktan kod çalıştırma açığı (CVE-2026-30001)',
        publishedAt: DateTime(2026, 12, 9),
        unread: true,
      );
      expect(alert.isSecurityAlert, isTrue);
      expect(alert.heading, 'Kritik Güvenlik Uyarısı');
      expect(alert.body, 'Adobe ColdFusion uzaktan kod çalıştırma açığı (CVE-2026-30001)');
      expect(alert.subText, isNull);
      final kev = AppNotification(
        id: 'cve-2026-22222',
        area: Area.security,
        title: 'Aktif İstismar Uyarısı | Fortinet FortiOS bellek taşması açığı (CVE-2026-22222)',
        publishedAt: DateTime(2026, 12, 9),
        unread: true,
        summary: 'Özet uyarı bildiriminde kullanılmaz.',
      );
      expect(kev.heading, 'Aktif İstismar Uyarısı');
      expect(kev.body, 'Fortinet FortiOS bellek taşması açığı (CVE-2026-22222)');
      expect(kev.subText, isNull);

      final news = AppNotification(
        id: 'n1',
        area: Area.security,
        title: 'Yeni fidye yazılımı kampanyası',
        publishedAt: DateTime(2026, 12, 9),
        unread: true,
        summary: 'Saldırganlar hastanelerin\nyedeklerini   şifreledi.',
      );
      expect(news.isSecurityAlert, isFalse);
      expect(news.heading, 'Yeni fidye yazılımı kampanyası');
      expect(news.body, 'Saldırganlar hastanelerin yedeklerini şifreledi.', reason: 'tek satıra indirilir');
      expect(news.subText, Area.security.label);

      // Özet yoksa (ya da boşsa) metin alanın adı olur; bildirim metni boş kalmaz.
      for (final summary in [null, '  ']) {
        final bare = AppNotification(
          id: 'n2',
          area: Area.security,
          title: 'Başlık',
          publishedAt: DateTime(2026, 12, 9),
          unread: true,
          summary: summary,
        );
        expect(bare.heading, 'Başlık');
        expect(bare.body, Area.security.label);
      }

      // Uzun özet kelime sınırında kısaltılır ve "…" ile biter.
      final long = AppNotification(
        id: 'n3',
        area: Area.security,
        title: 'Başlık',
        publishedAt: DateTime(2026, 12, 9),
        unread: true,
        summary: List.filled(40, 'kelime').join(' '),
      );
      expect(long.body.length, lessThanOrEqualTo(AppNotification.bodyLimit));
      expect(long.body, endsWith('kelime…'));

      // Özet kaydedilip geri okunur, okundu yapılınca da korunur; eski kayıtlarda (özetsiz) null'dır.
      final restored = AppNotification.fromJson(news.toJson())!;
      expect(restored.summary, news.summary);
      expect(restored.read().summary, news.summary);
      expect(restored.read().unread, isFalse);
      final legacy = news.toJson()..remove('summary');
      expect(AppNotification.fromJson(legacy)!.summary, isNull);
      expect(AppNotification.fromJson(legacy)!.body, Area.security.label);
    });

    final cves = CveInfo.parse(fixture('cves.json'));

    test('cves.json okunur; bozuk kayıt atlanır, yapay zeka metni kalıp metnin önüne geçer', () {
      expect(cves.map((c) => c.id), ['CVE-2026-142748', 'CVE-2026-22222', 'CVE-2026-33333', 'CVE-2026-44444']);
      final iis = cves.first;
      expect(iis.name, '.NET Framework ve IIS uzaktan kod çalıştırma açığı');
      expect(iis.intro, startsWith('Microsoft tarafından 2 Aralık 2026'));
      expect(iis.actions, hasLength(2));
      expect(iis.attackPath, startsWith('Ağ üzerinden'));
      expect(iis.technology, 'Microsoft .NET Framework');
      expect(iis.riskLabel, 'Kritik (CVSS 9.8/10)');
      expect(iis.patchLabel, 'Yayımlandı');
      expect(iis.headline, 'Kritik Güvenlik Uyarısı');
      expect(iis.advisoryUrl, startsWith('https://msrc.microsoft.com/'));

      final forti = cves[1];
      expect(forti.name, 'Fortinet FortiOS bellek taşması açığı', reason: 'yapay zeka metni yoksa kalıp metin');
      expect(forti.headline, 'Aktif İstismar Uyarısı');
      expect(forti.patchLabel, 'Yayımlandı (düzeltilmiş sürüm: 7.4.6)');
      expect(forti.kevDueDate, DateTime(2026, 12, 15));
      expect(forti.ransomware, isTrue);
      expect(forti.descriptionTr, startsWith('FortiOS SSL-VPN bileşenindeki'));
      expect(iis.descriptionTr, isNull);

      expect(cves[2].technology, 'Ürün bilgisi bekleniyor', reason: 'CVE.org kaydı henüz okunmadı');
      final unknown = CveInfo.fromJson({
        'id': 'CVE-2026-55555',
        'publishedAt': '2026-12-08T10:00:00Z',
        'score': 5.0,
        'enriched': true,
      });
      expect(unknown!.technology, 'Belirtilmemiş', reason: 'kayıt okundu ama ürün yazılmamış');
      expect(cves[2].patchLabel, startsWith('Doğrulanmadı'), reason: 'CVE.org kaydı okunmadıysa yama durumu bilinmez');
      // Bülten metni olmayan eski kayıt: özgün açıklama ve CWE gösterilir.
      expect(cves[3].name, 'CVE-2026-44444');
      expect(cves[3].intro, 'Stored XSS in Example CMS.');
      expect(cves[3].weakness, 'CWE-79');
      expect(cves[3].patchLabel, 'Henüz yayımlanmadı');
      expect(() => CveInfo.parse('<html>'), throwsFormatException);
    });

    test('büyük cves.json arka planda ayrıştırılır; sonuç eşzamanlı ayrıştırmayla aynıdır', () async {
      // Küçük gövde (test verisi) eşzamanlı yoldan geçer.
      expect((await CveInfo.parseInBackground(fixture('cves.json'))).map((c) => c.id), cves.map((c) => c.id));

      // Eşiği aşan gövde: kayıtları çoğaltıp ayrı isolate yolunu zorla.
      final decoded = jsonDecode(fixture('cves.json')) as Map<String, dynamic>;
      final items = decoded['items'] as List<dynamic>;
      final big = <dynamic>[];
      var copy = 0;
      while (jsonEncode({'items': big}).length < CveInfo.backgroundThreshold) {
        for (final item in items) {
          big.add(item is Map<String, dynamic> && item['id'] is String ? {...item, 'id': '${item['id']}-$copy'} : item);
        }
        copy++;
      }
      final body = jsonEncode({...decoded, 'items': big});
      expect(body.length, greaterThanOrEqualTo(CveInfo.backgroundThreshold));

      final inline = CveInfo.parse(body);
      final background = await CveInfo.parseInBackground(body);
      String summary(CveInfo c) => [
        c.id,
        c.publishedAt.toIso8601String(),
        c.score,
        c.vector,
        c.cwes,
        c.technology,
        c.descriptionTr,
        c.url,
        c.kev,
        c.kevDueDate,
        c.ransomware,
        c.versions,
        c.patchLabel,
        c.enriched,
        c.name,
        c.intro,
        c.actions,
        c.attackPath,
        c.weakness,
      ].join('|');
      expect(background, hasLength(inline.length));
      expect(background.map(summary).toList(), inline.map(summary).toList());
      await expectLater(CveInfo.parseInBackground('<html>${' ' * CveInfo.backgroundThreshold}'), throwsA(anything));
    });

    test('eşik süzgeci: varsayılan 7.0+, aktif istismar edilenler üstte, sonra en yeniler', () {
      expect(cveBulletinList(cves, 7).map((c) => c.id), ['CVE-2026-22222', 'CVE-2026-33333', 'CVE-2026-142748']);
      expect(cveBulletinList(cves, 9).map((c) => c.id), ['CVE-2026-142748']);
      expect(cveBulletinList(cves, 4), hasLength(4));
      expect(CvssSeverity.of(9), CvssSeverity.critical);
      expect(CvssSeverity.of(8.9), CvssSeverity.high);
      expect(CvssSeverity.of(4), CvssSeverity.medium);
      expect(CvssSeverity.of(3.9), CvssSeverity.low);
    });

    test('seçilen eşik telefonda saklanır; geçersiz değer varsayılana döner', () async {
      SharedPreferences.setMockInitialValues({});
      var prefs = await SharedPreferences.getInstance();
      var container = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
      expect(container.read(cvssMinProvider), 7);
      container.read(cvssMinProvider.notifier).set(9);
      expect(container.read(cvssMinProvider), 9);
      container.read(cvssMinProvider.notifier).set(5);
      expect(container.read(cvssMinProvider), 9, reason: 'seçenek dışı eşik yok sayılır');
      container.dispose();
      container = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
      expect(container.read(cvssMinProvider), 9);
      container.dispose();

      SharedPreferences.setMockInitialValues({PrefKeys.cvssMin: 6});
      prefs = await SharedPreferences.getInstance();
      container = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
      expect(container.read(cvssMinProvider), 7);
      container.dispose();
    });
  });

  group('Yeni özellikler', () {
    final items = parseNews(fixture('news.json')).items.where((n) => n.readable).toList();

    test('Tümü en yeniden eskiye; filtreden "Eskiden yeniye" seçilirse o uygulanır', () {
      final all = homeFeed(
        items,
        tab: HomeTab.all,
        interests: Area.defaultInterests,
        time: TimeFilter.all,
        sort: SortOrder.recommended,
        now: testNow,
      );
      for (var i = 1; i < all.length; i++) {
        expect(all[i - 1].publishedAt.isBefore(all[i].publishedAt), isFalse);
      }
      final oldest = homeFeed(
        items,
        tab: HomeTab.all,
        interests: const [],
        time: TimeFilter.all,
        sort: SortOrder.oldest,
        now: testNow,
      );
      expect(oldest.first.publishedAt.isAfter(oldest.last.publishedAt), isFalse);
      final hubAll = hubItems(
        items,
        area: Area.ai,
        subtopic: null,
        time: TimeFilter.all,
        sort: SortOrder.recommended,
        now: testNow,
      );
      expect(hubAll.every((n) => n.area == Area.ai), isTrue);
      expect(hubAll.first.publishedAt.isBefore(hubAll.last.publishedAt), isFalse);
    });

    test('benzer haberler: kendisi yok, okunabilir, önce aynı alt başlık ve alan', () {
      final item = items.firstWhere((n) => n.subtopic != null);
      final related = relatedItems(item, items, testNow);
      expect(related, isNotEmpty);
      expect(related.length, lessThanOrEqualTo(5));
      expect(related.any((n) => n.id == item.id), isFalse);
      expect(related.every((n) => n.readable), isTrue);
      expect(related.first.area, item.area);
    });

    test('paylaşım bağlantısı ve gelen bağlantıdan haber kimliği', () {
      final item = items.first;
      expect(shareText(item), '${item.title}\nhttps://techpulse-labs.github.io/techpulse/h/${item.id}');
      expect(AppConfig.shareLink('abc'), 'https://techpulse-labs.github.io/techpulse/h/abc');
      const id = '1dc2762f4f39da9084325249';
      expect(PlatformBridge.articleId('techpulse://h/$id'), id);
      expect(PlatformBridge.articleId('https://techpulse-labs.github.io/techpulse/h/$id'), id);
      expect(PlatformBridge.articleId('https://techpulse-labs.github.io/techpulse/h/$id?utm=wa'), id);
      expect(PlatformBridge.articleId('https://example.com/haber'), isNull);
      expect(PlatformBridge.articleId(null), isNull);
    });

    test('OWASP Top 10: 2003-2025 arası sekiz sürüm, her biri on risk', () {
      expect(kOwaspEditions.map((e) => e.year), [2025, 2021, 2017, 2013, 2010, 2007, 2004, 2003]);
      for (final edition in kOwaspEditions) {
        expect(edition.risks, hasLength(10), reason: '${edition.year}');
        expect(edition.risks.map((r) => r.code).toSet(), hasLength(10));
        expect(edition.risks.every((r) => r.tr.isNotEmpty && r.desc.isNotEmpty && r.en.isNotEmpty), isTrue);
      }
      expect(kOwaspEditions.first.risks[2].en, 'Software Supply Chain Failures');
      expect(kOwaspEditions.first.risks[9].en, 'Mishandling of Exceptional Conditions');
      expect(kOwaspEditions[1].risks[9].en, 'Server-Side Request Forgery (SSRF)');
    });

    test('alan sekmeleri istenen ad ve sırada: Tümü, alt başlıklar, Siber Güvenlik’te OWASP; bilgi kartları kısa', () {
      const expected = {
        Area.security: ['Tümü', 'CVE ve Exploit', 'Aktif Tehditler', 'Tespit Kuralları', 'Güvenlik Araçları', 'OWASP'],
        Area.software: [
          'Tümü',
          "Framework'ler",
          'Paketler',
          'Geliştirici Araçları',
          'Breaking Changes',
          'Web Standartları',
        ],
        Area.ai: ['Tümü', 'Modeller', "Benchmark'lar", 'Veri Setleri', 'Araçlar', 'Araştırmalar'],
        Area.mobile: ['Tümü', "SDK'lar", 'Paketler', 'Mağaza Kuralları', 'Performans', 'Breaking Changes'],
        Area.embedded: [
          'Tümü',
          'Mikrodenetleyiciler',
          'RTOS ve Firmware',
          'Protokoller',
          'Donanım Araçları',
          'Errata ve Güvenlik',
        ],
        Area.cloud: [
          'Tümü',
          'Kubernetes',
          'IaC ve Otomasyon',
          'CI/CD Araçları',
          'Bulut Servisleri',
          'Kesintiler ve Güvenlik',
        ],
        Area.data: [
          'Tümü',
          'Veri Kaynakları',
          'Veri Mühendisliği',
          'Kütüphaneler',
          'İstatistik ve Deney',
          'Görselleştirme',
        ],
        Area.gamedev: ['Tümü', 'Oyun Motorları', 'Grafik ve Shader', 'Fizik ve AI', 'Asset ve Araçlar', 'Mağaza'],
        Area.os: ['Tümü', 'Linux', 'Windows', 'macOS', 'Çekirdek ve Sürücüler', 'Sürümler ve Destek'],
        Area.network: [
          'Tümü',
          'Protokoller',
          'Ağ Donanımı',
          'Kablosuz ve Mobil',
          'İnternet Altyapısı',
          'Ağ Yönetimi ve Güvenliği',
        ],
      };
      for (final area in Area.values) {
        final tabs = hubTabs(area);
        expect(tabs.map((t) => t.name), expected[area], reason: area.label);
        expect(tabs.first.all, isTrue);
        expect(tabs.where((t) => t.subtopic != null).map((t) => t.subtopic), area.subtopics.map((s) => s.name));
        for (final tab in tabs) {
          expect(tab.desc.trim().endsWith('.'), isTrue, reason: tab.name);
          expect(tab.desc.split(' ').length, greaterThan(8), reason: tab.name);
          expect(tab.desc.length, lessThan(160), reason: 'bilgi kartı kısa: ${tab.name}');
        }
      }
      expect(hubTabs(Area.security).last.owasp, isTrue);
      expect(hubTabs(Area.ai).any((t) => t.owasp), isFalse);
      // Aynı ad iki alanda: alanıyla birlikte değerlendirilir.
      expect(isSubtopicOf(Area.software, 'Paketler') && isSubtopicOf(Area.mobile, 'Paketler'), isTrue);
      expect(isSubtopicOf(Area.ai, 'Paketler'), isFalse);
      expect(isSubtopicOf(null, 'Modeller'), isFalse);
    });

    test('tema: yazı renkleri belirgin (yeterli kontrast)', () {
      double luminance(Color c) => c.computeLuminance();
      double contrast(Color a, Color b) {
        final l1 = luminance(a), l2 = luminance(b);
        return (math.max(l1, l2) + 0.05) / (math.min(l1, l2) + 0.05);
      }

      expect(contrast(TpColors.light.textMuted, TpColors.light.bgApp), greaterThan(9));
      expect(contrast(TpColors.light.textBody, TpColors.light.bgApp), greaterThan(14));
      expect(contrast(TpColors.darkPalette.textMuted, TpColors.darkPalette.bgApp), greaterThan(10));
      expect(contrast(TpColors.darkPalette.textBody, TpColors.darkPalette.bgApp), greaterThan(14));
    });
  });

  group('Arama, sözlük ve alan sekmeleri', () {
    test('arama: Türkçe karakter ve büyük/küçük harf farkı gözetilmez; bütün kelimeler aranır', () {
      expect(Search.normalize('Güvenlik AÇIĞI İstanbul'), 'guvenlik acigi istanbul');
      expect(Search.tokens('  siber   GÜVENLİK '), ['siber', 'guvenlik']);
      final rows = ['Siber güvenlik haberi', 'Güvenlik', 'Yapay zekâ ve güvenlik', 'Bambaşka'];
      expect(Search.run(rows, Search.tokens('guvenlik'), primary: (r) => r), [rows[0], rows[1], rows[2]]);
      expect(Search.run(rows, Search.tokens('zeka guvenlik'), primary: (r) => r), [rows[2]]);
      // Başlıkta geçen, yalnızca açıklamada geçenden önce gelir.
      final hits = Search.run(
        [('A', 'oyun motoru'), ('oyun', 'B')],
        Search.tokens('oyun'),
        primary: (x) => x.$1,
        secondary: (x) => x.$2,
      );
      expect(hits.first.$1, 'oyun');
      final news = parseNews(fixture('news.json')).items;
      final target = news.firstWhere((n) => n.readable);
      final word = target.title.split(' ').firstWhere((w) => w.length > 5);
      expect(Search.news(news, word).map((n) => n.id), contains(target.id));
      expect(Search.news(news, 'zzzzqqq'), isEmpty);
    });

    test('sözlük: temel kavram yalnızca ilk geçtiği yerde, editörün açıkladığı kavram hiç işaretlenmez', () {
      final forms = <String>[for (final e in kGlossary) ...e.allForms];
      expect(forms.toSet().length, forms.length, reason: 'aynı yazım iki kavramda olmamalı');
      for (final e in kGlossary) {
        expect(e.desc.trim().endsWith('.'), isTrue, reason: e.term);
        expect(e.title, isNotEmpty);
      }
      final scope = GlossaryScope();
      final parts = Glossary.split(
        'ML-KEM ve ML-DSA, TLS ile; CVE-2026-1234 ve GPT-5 işaretlenmez. TLS tekrar.',
        scope,
      );
      final marked = [
        for (final p in parts)
          if (p.$2 != null) p.$1,
      ];
      expect(marked, ['ML-KEM', 'ML-DSA', 'TLS']);
      expect(
        parts.map((p) => p.$1).join(),
        'ML-KEM ve ML-DSA, TLS ile; CVE-2026-1234 ve GPT-5 işaretlenmez. TLS tekrar.',
      );
      // Sonraki paragrafta aynı kavram yeniden işaretlenmez; Türkçe ekli yazım tanınır.
      expect(
        [
          for (final p in Glossary.split("API'ler ve TLS", scope))
            if (p.$2 != null) p.$1,
        ],
        ['API'],
      );
      final excluded = Glossary.excludedBy([
        ('rsa', 'RSA (Rivest-Shamir-Adleman)'),
        ('x', 'Sıfır Gün Açığı (zero-day)'),
      ]);
      expect(excluded, containsAll(['RSA', 'zero-day']));
      final scoped = GlossaryScope(excluded: excluded);
      expect(
        [
          for (final p in Glossary.split('RSA ve AES', scoped))
            if (p.$2 != null) p.$1,
        ],
        ['AES'],
      );
      expect(Glossary.lookup('hardening')!.tr, 'Sıkılaştırma');
      expect(Glossary.trFor('TLS (Transport Layer Security)'), 'Taşıma Katmanı Güvenliği');
      expect(Glossary.trFor('Kubernetes'), isNull);
    });

    test('alan sekmeleri: alt başlıkta yalnızca o alanın o konusu; en güncel üstte', () {
      final news = parseNews(fixture('news.json')).items.where((n) => n.readable).toList();
      // Başka alanda aynı adı taşıyan haber ("Paketler") karışmaz.
      final mobilePackage = NewsItem.fromJson({
        ...news.first.raw,
        'id': 'paket',
        'area': 'mobile',
        'subtopic': 'Paketler',
      });
      final webOnly = hubItems(
        [...news, mobilePackage],
        area: Area.software,
        subtopic: 'Paketler',
        time: TimeFilter.all,
        sort: SortOrder.recommended,
        now: testNow,
      );
      expect(webOnly.any((n) => n.id == 'paket'), isFalse);
      for (final area in Area.values) {
        final all = hubItems(
          news,
          area: area,
          subtopic: null,
          time: TimeFilter.all,
          sort: SortOrder.recommended,
          now: testNow,
        );
        expect(all.every((n) => n.area == area), isTrue);
        for (final sub in area.subtopics) {
          final list = hubItems(
            news,
            area: area,
            subtopic: sub.name,
            time: TimeFilter.all,
            sort: SortOrder.recommended,
            now: testNow,
          );
          expect(list.every((n) => n.subtopic == sub.name && n.area == area), isTrue);
          for (var i = 1; i < list.length; i++) {
            expect(list[i - 1].publishedAt.isBefore(list[i].publishedAt), isFalse);
          }
        }
      }
      expect(news.where((n) => n.isArticle), isNotEmpty);
    });
  });

  group('Bir yıllık arşiv', () {
    test(
      '"1 yıl" kartları aylık dosyalardan gelir; değişmeyen ay önbellekten okunur, ağ yoksa önbellek kullanılır',
      () async {
        final base = parseNews(fixture('news.json')).items.firstWhere((n) => n.readable);
        final card = {
          ...base.raw,
          'id': 'yil1',
          'publishedAt': '2026-06-10T09:00:00.000Z',
          'content': null,
          'archived': true,
        };
        String month(String hash) => jsonEncode({
          'schemaVersion': 1,
          'generatedAt': '2026-12-03T13:00:00Z',
          'hash': hash,
          'items': [card],
        });
        final source = FakeSource({
          ...allFixtures(),
          'archive/months/index.json': jsonEncode({
            'schemaVersion': 1,
            'generatedAt': '2026-12-03T13:00:00Z',
            'months': {'2026-06': 'aaa'},
          }),
          'archive/months/2026-06.json': month('aaa'),
        });
        final store = MemoryStore();
        ProviderContainer make() {
          final c = ProviderContainer(
            overrides: [
              localStoreProvider.overrideWithValue(store),
              dataSourceProvider.overrideWithValue(source),
              clockProvider.overrideWithValue(() => testNow),
            ],
          );
          addTearDown(c.dispose);
          return c;
        }

        final first = await make().read(yearCardsProvider.future);
        expect(first.map((n) => n.id), ['yil1']);
        expect(first.single.isArchivedCard, isTrue);
        expect(await store.readCache(monthCacheKey('2026-06')), isNotNull);

        final calls = source.calls;
        expect((await make().read(yearCardsProvider.future)).map((n) => n.id), ['yil1']);
        expect(source.calls, calls + 1, reason: 'yalnızca dizin indirilir; ay önbellekten');

        source.offline = true;
        expect((await make().read(yearCardsProvider.future)).map((n) => n.id), [
          'yil1',
        ], reason: 'çevrimdışı: önbellek');
        expect(monthCacheKeys(testNow), containsAll([monthCacheKey('2026-12'), monthCacheKey('2025-12')]));
        expect(monthCacheKeys(testNow), isNot(contains(monthCacheKey('2025-11'))));
      },
    );
  });
}
