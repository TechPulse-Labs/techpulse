import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/areas.dart';
import '../core/config.dart';
import '../core/theme.dart';
import '../data/data_source.dart';
import '../data/local_store.dart';
import '../data/cve.dart';
import '../data/models.dart';
import '../data/repository.dart';
import 'custom_areas.dart';
import 'feed_logic.dart';
import 'notification_prefs.dart';
import 'topic_match.dart';

// ---------------------------------------------------------------------------
// Altyapı. main.dart gerçek nesneleri, testler sahtelerini verir (override).
// ---------------------------------------------------------------------------

final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('main.dart içinde override edilmeli'),
);

final localStoreProvider = Provider<LocalStore>((ref) => MemoryStore());

final dataSourceProvider = Provider<DataSource>((ref) => HttpDataSource(baseUrl: AppConfig.apiBaseUrl));

final repositoryProvider = Provider<TechPulseRepository>(
  (ref) => TechPulseRepository(ref.watch(dataSourceProvider), ref.watch(localStoreProvider)),
);

/// Testlerde sabit bir "şimdi" vermek için.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

// ---------------------------------------------------------------------------
// Veri: önce önbellek, sonra ağ.
// ---------------------------------------------------------------------------

Feed<NewsItem> parseNews(String body) => Feed.parse(body, NewsItem.fromJson);

final newsProvider = StreamProvider<Snapshot<Feed<NewsItem>>>(
  (ref) => ref.watch(repositoryProvider).watch(Endpoint.news, parseNews),
);

/// Güvenlik açığı bülteni; yalnızca "CVE ve Exploit" sekmesi açılınca indirilir. Büyük dosya arka planda ayrıştırılır.
final cvesProvider = StreamProvider<Snapshot<List<CveInfo>>>(
  (ref) => ref.watch(repositoryProvider).watch(Endpoint.cves, CveInfo.parseInBackground),
);

/// Bültende gösterilecek en düşük CVSS puanı (telefonda saklanır): 9.0+ kritik, 7.0+ yüksek (varsayılan), 4.0+ orta.
class CvssMinController extends Notifier<int> {
  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  static const options = [9, 7, 4];
  static const fallback = 7;

  @override
  int build() {
    final value = _prefs.getInt(PrefKeys.cvssMin);
    return options.contains(value) ? value! : fallback;
  }

  void set(int min) {
    if (!options.contains(min)) return;
    state = min;
    unawaited(_prefs.setInt(PrefKeys.cvssMin, min));
  }
}

final cvssMinProvider = NotifierProvider<CvssMinController, int>(CvssMinController.new);

final weeklyProvider = StreamProvider<Snapshot<Weekly>>(
  (ref) => ref.watch(repositoryProvider).watch(Endpoint.weekly, Weekly.parse),
);

/// Uygulamada gösterilen haberler (alanı ve metni olanlar), en yeniden eskiye.
final articlesProvider = Provider<List<NewsItem>>((ref) {
  final items = ref.watch(newsProvider).value?.data.items ?? const <NewsItem>[];
  return items.where((n) => n.readable).toList()..sort((a, b) => b.publishedAt.compareTo(a.publishedAt));
});

/// Akıştan düşmüş haberlerin kartları (30 güne kadar). İlk kez izlendiğinde, yani bir alan sayfası açılınca ya da
/// "1 ay"/"1 yıl" filtresi seçilince indirilir; ana akış (news.json) bir haftalık kalır.
final archiveCardsProvider = StreamProvider<Snapshot<Feed<NewsItem>>>(
  (ref) => ref.watch(repositoryProvider).watch(Endpoint.archiveCards, parseNews),
);

/// Arşiv kartları: akışta olanlar, gizlenenler ve alanı olmayanlar çıkarılır. İndirilemezse boş liste.
final archivedItemsProvider = Provider<List<NewsItem>>((ref) {
  final cards = ref.watch(archiveCardsProvider).value?.data.items ?? const <NewsItem>[];
  if (cards.isEmpty) return const <NewsItem>[];
  final inFeed = {for (final n in ref.watch(articlesProvider)) n.id};
  return [
    for (final n in cards)
      if (n.isArchivedCard && !n.hidden && n.area != null && !inFeed.contains(n.id)) n,
  ];
});

/// Akış ve arşiv kartları birlikte (alan sayfası ve uzun zaman filtreleri için).
final extendedArticlesProvider = Provider<List<NewsItem>>(
  (ref) => [...ref.watch(articlesProvider), ...ref.watch(archivedItemsProvider)],
);

/// Bir yıllık kart arşivinin aylık dosyalarının önbellek anahtarı (ör. `month_2026-12`).
String monthCacheKey(String month) => 'month_$month';

/// Telefonda tutulan aylık kart önbellekleri: içinde bulunulan ay ve önceki 12 ay; daha eskileri açılışta silinir.
Set<String> monthCacheKeys(DateTime now) => {
  for (var i = 0; i <= 12; i++)
    monthCacheKey(
      '${DateTime(now.year, now.month - i).year.toString().padLeft(4, '0')}-'
      '${DateTime(now.year, now.month - i).month.toString().padLeft(2, '0')}',
    ),
};

final _monthPattern = RegExp(r'^\d{4}-\d{2}$');
final _hashPattern = RegExp(r'"hash":"([0-9a-f]+)"');

/// "1 yıl" filtresi: son bir yılın metinsiz haber kartları (v1/archive/months). Yalnızca bu filtre seçilince
/// indirilir. Dizindeki özeti değişmemiş aylar telefondaki önbellekten okunur; çoğunlukla yalnızca içinde bulunulan
/// ay indirilir. Ağ yoksa önbellekteki aylar gösterilir.
final yearCardsProvider = FutureProvider<List<NewsItem>>((ref) async {
  final source = ref.watch(dataSourceProvider);
  final store = ref.watch(localStoreProvider);
  Future<CachedBody?> cached(String month) async {
    try {
      return await store.readCache(monthCacheKey(month));
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic>? months;
  try {
    final index = jsonDecode(await source.getText('archive/months/index.json'));
    final raw = index is Map<String, dynamic> ? index['months'] : null;
    if (raw is Map<String, dynamic>) months = raw;
  } catch (_) {
    months = null; // çevrimdışı: yalnızca önbellekteki aylar
  }
  final now = ref.read(clockProvider)();
  final wanted =
      months?.keys.where(_monthPattern.hasMatch) ?? monthCacheKeys(now).map((k) => k.substring('month_'.length));
  final out = <NewsItem>[];
  for (final month in wanted) {
    final old = await cached(month);
    final hash = months?[month];
    var body =
        old != null &&
            (months == null ||
                _hashPattern.firstMatch(old.body.substring(0, old.body.length.clamp(0, 300)))?.group(1) == hash)
        ? old.body
        : null;
    if (body == null && months != null) {
      try {
        body = await source.getText('archive/months/$month.json');
        await store.writeCache(monthCacheKey(month), body);
      } catch (_) {
        body = old?.body;
      }
    }
    if (body == null) continue;
    try {
      out.addAll(parseNews(body).items);
    } catch (_) {
      // Bozuk bir ay diğerlerini etkilemez.
    }
  }
  return out;
});

/// "1 yıl" filtresi için: akış, 30 günlük arşiv kartları ve bir yıllık kartlar (tekrarsız).
final yearArticlesProvider = Provider<List<NewsItem>>((ref) {
  final base = ref.watch(extendedArticlesProvider);
  final year = ref.watch(yearCardsProvider).value ?? const <NewsItem>[];
  if (year.isEmpty) return base;
  final seen = {for (final n in base) n.id};
  return [
    ...base,
    for (final n in year)
      if (n.isArchivedCard && !n.hidden && n.area != null && seen.add(n.id)) n,
  ];
});

final weeklyDataProvider = Provider<Weekly>((ref) => ref.watch(weeklyProvider).value?.data ?? Weekly.empty);

/// Alt menüde zaten açık olan "Akış"a dokunulunca akış en üste kayar (logoya dokunmak gibi). Her dokunuşta
/// sayaç artar; [HomeTopRequest.refresh] true ise akış ayrıca yenilenir.
@immutable
class HomeTopRequest {
  const HomeTopRequest(this.serial, {required this.refresh});

  final int serial;
  final bool refresh;
}

class HomeTopController extends Notifier<HomeTopRequest> {
  @override
  HomeTopRequest build() => const HomeTopRequest(0, refresh: false);

  void request({required bool refresh}) => state = HomeTopRequest(state.serial + 1, refresh: refresh);
}

final homeTopProvider = NotifierProvider<HomeTopController, HomeTopRequest>(HomeTopController.new);

/// Alt menüde zaten açık olan Keşfet, Kaydedilen veya Ayarlar sekmesine dokunulunca o sekme en üste kayar. Her
/// dokunuşta sayaç artar; dinleyen ekran yalnızca kendi sekmesi için kayar.
class TabTopController extends Notifier<(AppTab, int)> {
  @override
  (AppTab, int) build() => (AppTab.home, 0);

  void request(AppTab tab) => state = (tab, state.$2 + 1);
}

final tabTopProvider = NotifierProvider<TabTopController, (AppTab, int)>(TabTopController.new);

/// [tab] sekmesinin ekranı için: alt menüde bu sekmeye yeniden dokunulunca [scroll] en üste kayar.
void listenTabTop(WidgetRef ref, AppTab tab, ScrollController scroll) {
  ref.listen(tabTopProvider, (previous, next) {
    if (next.$1 == tab && scroll.hasClients) {
      scroll.animateTo(0, duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
    }
  });
}

/// Akışı ağdan yeniler. Başarısız olursa kullanıcıya gösterilecek hatayı döndürür.
Future<AppException?> refreshFeeds(WidgetRef ref) async {
  final repo = ref.read(repositoryProvider);
  try {
    await repo.refresh(Endpoint.news, parseNews);
    ref.invalidate(newsProvider);
  } catch (error) {
    return AppException.from(error);
  }
  try {
    await repo.refresh(Endpoint.weekly, Weekly.parse);
    ref.invalidate(weeklyProvider);
  } catch (_) {
    // Haftalık özet alınamazsa akış yine günceldir.
  }
  // Arşiv kartları yalnızca daha önce indirildiyse yenilenir.
  if (ref.read(archiveCardsProvider.exists)) {
    try {
      await repo.refresh(Endpoint.archiveCards, parseNews);
      ref.invalidate(archiveCardsProvider);
    } catch (_) {
      // Arşiv alınamazsa akış yine günceldir.
    }
  }
  if (ref.read(yearCardsProvider.exists)) ref.invalidate(yearCardsProvider);
  // Bülten yalnızca daha önce açıldıysa yenilenir.
  if (ref.read(cvesProvider.exists)) {
    try {
      await repo.refresh(Endpoint.cves, CveInfo.parseInBackground);
      ref.invalidate(cvesProvider);
    } catch (_) {
      // Bülten alınamazsa akış yine günceldir.
    }
  }
  return null;
}

// ---------------------------------------------------------------------------
// Tercihler (telefonda saklanır)
// ---------------------------------------------------------------------------

abstract final class PrefKeys {
  static const onboardingSeen = 'techpulse_onboarding_seen';
  static const userName = 'techpulse_user_name';
  static const interests = 'techpulse_interests';
  static const customAreas = 'techpulse_custom_areas';
  static const theme = 'techpulse_theme';
  static const font = 'techpulse_font_size';
  static const originalTitle = 'techpulse_original_title';
  static const notifications = 'techpulse_notifications';
  static const notifiedIds = 'techpulse_notified_ids';
  static const notificationOrder = 'techpulse_notification_order';
  static const cvssMin = 'techpulse_cvss_min';
  // "_v2": önceki sürümlerde bildirim eklentisi yayın derlemesinde başlatılamadığı için izin penceresi hiç
  // görünmeden "soruldu" sayılmıştı; bu sürümde herkese bir kez daha sorulur.
  static const notificationPermissionAsked = 'techpulse_notification_permission_asked_v2';
}

@immutable
class Settings {
  const Settings({
    required this.themeMode,
    required this.font,
    required this.showOriginalTitle,
    required this.name,
    required this.interests,
    required this.onboardingSeen,
  });

  final ThemeMode themeMode;
  final FontScale font;
  final bool showOriginalTitle;
  final String name;

  /// Seçili alanlar, prototipteki sırayla.
  final List<Area> interests;
  final bool onboardingSeen;

  Settings copyWith({
    ThemeMode? themeMode,
    FontScale? font,
    bool? showOriginalTitle,
    String? name,
    List<Area>? interests,
    bool? onboardingSeen,
  }) => Settings(
    themeMode: themeMode ?? this.themeMode,
    font: font ?? this.font,
    showOriginalTitle: showOriginalTitle ?? this.showOriginalTitle,
    name: name ?? this.name,
    interests: interests ?? this.interests,
    onboardingSeen: onboardingSeen ?? this.onboardingSeen,
  );
}

class SettingsController extends Notifier<Settings> {
  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  Settings build() {
    final p = _prefs;
    final storedInterests = p.getStringList(PrefKeys.interests);
    return Settings(
      themeMode: switch (p.getString(PrefKeys.theme)) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      },
      font: FontScale.fromName(p.getString(PrefKeys.font)),
      showOriginalTitle: p.getBool(PrefKeys.originalTitle) ?? false,
      name: p.getString(PrefKeys.userName) ?? '',
      interests: storedInterests == null
          ? Area.defaultInterests
          : _ordered(storedInterests.map(Area.fromId).whereType<Area>()),
      onboardingSeen: p.getString(PrefKeys.onboardingSeen) == '1',
    );
  }

  static List<Area> _ordered(Iterable<Area> areas) {
    final set = areas.toSet();
    return Area.topicOrder.where(set.contains).toList();
  }

  void setTheme(ThemeMode mode) {
    state = state.copyWith(themeMode: mode);
    unawaited(
      _prefs.setString(PrefKeys.theme, switch (mode) {
        ThemeMode.light => 'light',
        ThemeMode.dark => 'dark',
        ThemeMode.system => 'system',
      }),
    );
  }

  void setFont(FontScale font) {
    state = state.copyWith(font: font);
    unawaited(_prefs.setString(PrefKeys.font, font.name));
  }

  void setShowOriginalTitle(bool value) {
    state = state.copyWith(showOriginalTitle: value);
    unawaited(_prefs.setBool(PrefKeys.originalTitle, value));
  }

  /// Boşluklar sadeleştirilir, en fazla 42 karakter.
  String setName(String raw) {
    var name = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (name.length > 42) name = name.substring(0, 42);
    state = state.copyWith(name: name);
    unawaited(_prefs.setString(PrefKeys.userName, name));
    return name;
  }

  void setInterests(Iterable<Area> areas) {
    final list = _ordered(areas);
    state = state.copyWith(interests: list);
    unawaited(_prefs.setStringList(PrefKeys.interests, list.map((a) => a.name).toList()));
  }

  void finishOnboarding() {
    state = state.copyWith(onboardingSeen: true);
    unawaited(_prefs.setString(PrefKeys.onboardingSeen, '1'));
  }

  /// "Başlangıç Tanıtımını Tekrar Gör".
  void showOnboarding() => state = state.copyWith(onboardingSeen: false);

  /// "Tüm verileri sil": alanlar varsayılana döner, isim silinir, orijinal başlık kapanır, yazı boyutu Normal.
  void resetPreferences() {
    setInterests(Area.defaultInterests);
    setName('');
    setShowOriginalTitle(false);
    setFont(FontScale.normal);
  }

  /// İlk açılıştaki tercih ekranı: hepsi birlikte kaydedilir ve tanıtım tamamlanır.
  void savePreferences({
    required Iterable<Area> interests,
    required String name,
    required bool showOriginalTitle,
    required FontScale font,
    required ThemeMode themeMode,
  }) {
    setInterests(interests);
    setName(name);
    setShowOriginalTitle(showOriginalTitle);
    setFont(font);
    setTheme(themeMode);
    finishOnboarding();
  }
}

final settingsProvider = NotifierProvider<SettingsController, Settings>(SettingsController.new);

// ---------------------------------------------------------------------------
// Kendi alanları ("+ Kendi alanını ekle"): telefonda saklanır.
// ---------------------------------------------------------------------------

/// Kayıtlı kendi alanları (eklenme sırasıyla).
List<CustomArea> readCustomAreas(SharedPreferences prefs) {
  final raw = prefs.getString(PrefKeys.customAreas);
  if (raw == null) return const [];
  try {
    final list = jsonDecode(raw);
    if (list is! List<dynamic>) return const [];
    final seen = <String>{};
    return [
      for (final item in list)
        if (CustomArea.fromJson(item) case final area? when seen.add(area.id)) area,
    ].take(kMaxCustomAreas).toList();
  } catch (_) {
    return const [];
  }
}

class CustomAreasController extends Notifier<List<CustomArea>> {
  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  List<CustomArea> build() => readCustomAreas(_prefs);

  /// Listeyi kaydeder: aynı alan bir kez, en fazla [kMaxCustomAreas] alan.
  void set(Iterable<CustomArea> areas) {
    final seen = <String>{};
    final list = [
      for (final a in areas)
        if (seen.add(a.id)) a,
    ].take(kMaxCustomAreas).toList();
    state = list;
    unawaited(_prefs.setString(PrefKeys.customAreas, jsonEncode([for (final a in list) a.toJson()])));
  }

  void remove(String id) => set(state.where((a) => a.id != id));

  /// "Tüm verileri sil".
  void clear() {
    state = const [];
    unawaited(_prefs.remove(PrefKeys.customAreas));
  }
}

final customAreasProvider = NotifierProvider<CustomAreasController, List<CustomArea>>(CustomAreasController.new);

/// Kendi alanlarının haberleri (bkz. topic_match.dart): akış ve 30 günlük arşiv kartları ayrı bir isolate'ta bir kez
/// taranır. Sonuç gelene kadar kendi alanlarının haberleri "Sizin İçin"de görünmez, alan sayfası yükleniyor gösterir.
final customMatchesProvider = FutureProvider<CustomMatches>((ref) async {
  final areas = ref.watch(customAreasProvider);
  if (areas.isEmpty) return CustomMatches.empty;
  final items = ref.watch(extendedArticlesProvider);
  final matched = await matchTopics(items, areas);
  return CustomMatches({for (final n in items) n.id}, matched);
});

// ---------------------------------------------------------------------------
// Kaydedilenler ve çalışma notları (SQLite'ta; haberin tamamı saklanır)
// ---------------------------------------------------------------------------

/// Okuma modu: Temel (sade) veya Teknik.
enum ReadingMode { simple, technical }

@immutable
class SavedEntry {
  const SavedEntry({required this.item, required this.savedAt, this.note = '', this.paraComments = const {}});

  final NewsItem item;
  final DateTime savedAt;

  /// Kişisel çalışma notu (en fazla 100 kelime).
  final String note;

  /// Satır arası notlar: `simple:0`, `technical:3` → not.
  final Map<String, String> paraComments;

  String get id => item.id;

  SavedEntry copyWith({String? note, Map<String, String>? paraComments}) => SavedEntry(
    item: item,
    savedAt: savedAt,
    note: note ?? this.note,
    paraComments: paraComments ?? this.paraComments,
  );

  static String paraKey(ReadingMode mode, int index) => '${mode.name}:$index';

  /// Yedek dosyası ve PDF için: "simple:2" → (Temel, 3. paragraf).
  static (ReadingMode, int)? parseParaKey(String key) {
    final parts = key.split(':');
    if (parts.length != 2) return null;
    final mode = ReadingMode.values.where((m) => m.name == parts[0]).firstOrNull;
    final index = int.tryParse(parts[1]);
    return mode == null || index == null ? null : (mode, index);
  }

  Map<String, dynamic> toJson() => {'v': 4, 'item': item.toJson(), 'note': note, 'paraComments': paraComments};

  static SavedEntry? fromRecord(BookmarkRecord record) {
    if (record.kind != BookmarkKind.news) return null;
    try {
      final decoded = jsonDecode(record.payload);
      if (decoded is! Map<String, dynamic>) return null;
      // 3. sürümde kaydın kendisi saklanıyordu; 4. sürümde not ve satır arası notlarla birlikte.
      final itemJson = decoded['v'] == 4 && decoded['item'] is Map<String, dynamic>
          ? decoded['item'] as Map<String, dynamic>
          : decoded;
      final comments = <String, String>{};
      final raw = decoded['paraComments'];
      if (raw is Map<String, dynamic>) {
        for (final e in raw.entries) {
          if (e.value is String && (e.value as String).trim().isNotEmpty) comments[e.key] = e.value as String;
        }
      }
      return SavedEntry(
        item: NewsItem.fromJson(itemJson),
        savedAt: record.savedAt,
        note: decoded['note'] is String ? decoded['note'] as String : '',
        paraComments: comments,
      );
    } catch (_) {
      return null;
    }
  }

  BookmarkRecord toRecord() => BookmarkRecord(
    key: BookmarkRecord.keyFor(BookmarkKind.news, id),
    kind: BookmarkKind.news,
    payload: jsonEncode(toJson()),
    savedAt: savedAt,
  );

  int get bytes => utf8.encode(jsonEncode(toJson())).length;
}

class SavedController extends AsyncNotifier<List<SavedEntry>> {
  LocalStore get _store => ref.read(localStoreProvider);

  @override
  Future<List<SavedEntry>> build() async {
    final records = await _store.records(UserList.bookmarks);
    return records.map(SavedEntry.fromRecord).whereType<SavedEntry>().toList();
  }

  List<SavedEntry> get _list => state.value ?? const [];

  SavedEntry? entry(String id) => _list.where((e) => e.id == id).firstOrNull;

  Future<SavedEntry> save(NewsItem item) async {
    final existing = entry(item.id);
    if (existing != null) return existing;
    final entry0 = SavedEntry(item: item, savedAt: ref.read(clockProvider)());
    state = AsyncData([entry0, ..._list]);
    await _store.saveRecord(UserList.bookmarks, entry0.toRecord());
    return entry0;
  }

  Future<void> remove(String id) async {
    state = AsyncData(_list.where((e) => e.id != id).toList());
    await _store.deleteRecord(UserList.bookmarks, BookmarkRecord.keyFor(BookmarkKind.news, id));
  }

  Future<void> _update(SavedEntry updated) async {
    state = AsyncData([for (final e in _list) e.id == updated.id ? updated : e]);
    await _store.saveRecord(UserList.bookmarks, updated.toRecord());
  }

  Future<void> setNote(String id, String note) async {
    final current = entry(id);
    if (current != null) await _update(current.copyWith(note: note.trim()));
  }

  Future<void> setParaComment(String id, String key, String text) async {
    final current = entry(id);
    if (current == null) return;
    final comments = Map<String, String>.of(current.paraComments);
    if (text.trim().isEmpty) {
      comments.remove(key);
    } else {
      comments[key] = text.trim();
    }
    await _update(current.copyWith(paraComments: comments));
  }

  /// Yedekten geri yükleme: kayıtlar aynen yazılır (aynı haber varsa yedektekiyle değişir).
  Future<void> restore(List<SavedEntry> entries) async {
    await _store.clearList(UserList.bookmarks);
    for (final e in entries) {
      await _store.saveRecord(UserList.bookmarks, e.toRecord());
    }
    state = AsyncData([...entries]..sort((a, b) => b.savedAt.compareTo(a.savedAt)));
  }

  Future<void> clear() async {
    state = const AsyncData([]);
    await _store.clearList(UserList.bookmarks);
  }
}

final savedProvider = AsyncNotifierProvider<SavedController, List<SavedEntry>>(SavedController.new);

final savedListProvider = Provider<List<SavedEntry>>((ref) => ref.watch(savedProvider).value ?? const []);

// ---------------------------------------------------------------------------
// Bildirimler (en fazla 50 kayıt; telefonda saklanır)
// ---------------------------------------------------------------------------

@immutable
class AppNotification {
  const AppNotification({
    required this.id,
    required this.area,
    required this.title,
    required this.publishedAt,
    required this.unread,
    this.summary,
  });

  /// Haber kimliği.
  final String id;
  final Area area;
  final String title;
  final DateTime publishedAt;
  final bool unread;

  /// Haberin Türkçe kısa özeti (yoksa ya da önceki sürümlerden kalan kayıtta null).
  final String? summary;

  /// Bildirim metninin en fazla uzunluğu (tek satır).
  static const bodyLimit = 120;

  /// Kritik güvenlik açığı uyarısı mı (veri hattının "cve-" kimlikli haberleri)?
  bool get isSecurityAlert => id.startsWith('cve-') && title.contains(' | ');

  /// Telefon bildiriminin başlığı: haberlerde haberin başlığı; güvenlik uyarılarında "Kritik Güvenlik Uyarısı",
  /// "Aktif İstismar Uyarısı" gibi uyarı türü.
  String get heading => isSecurityAlert ? title.substring(0, title.indexOf(' | ')).trim() : title;

  /// Telefon bildiriminin metni: güvenlik uyarılarında uyarı türü başlıkta olduğu için yalnızca açık adı ve CVE;
  /// haberlerde "ne oldu" özeti tek satıra (en fazla [bodyLimit] karakter) kısaltılır, özet yoksa alanın adı.
  String get body {
    if (isSecurityAlert) return title.substring(title.indexOf(' | ') + 3).trim();
    final text = (summary ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();
    if (text.isEmpty) return area.label;
    if (text.length <= bodyLimit) return text;
    // Kelime ortasından kesilmesin diye son boşlukta kesilir (çok gerideyse olduğu yerde).
    var cut = text.substring(0, bodyLimit - 1);
    final space = cut.lastIndexOf(' ');
    if (space > bodyLimit ~/ 2) cut = cut.substring(0, space);
    return '${cut.trimRight()}…';
  }

  /// Android bildiriminin küçük yazılı ek bilgisi: haberlerde alanın adı; güvenlik uyarılarında yok.
  String? get subText => isSecurityAlert ? null : area.label;

  /// Okundu durumu değişmiş kopya.
  AppNotification read() =>
      AppNotification(id: id, area: area, title: title, publishedAt: publishedAt, unread: false, summary: summary);

  Map<String, dynamic> toJson() => {
    'id': id,
    'area': area.name,
    'title': title,
    'publishedAt': publishedAt.toUtc().toIso8601String(),
    'unread': unread,
    if (summary != null) 'summary': summary,
  };

  static AppNotification? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final area = Area.fromId(json['area']);
    final date = json['publishedAt'] is String ? DateTime.tryParse(json['publishedAt'] as String)?.toLocal() : null;
    if (area == null || date == null || json['id'] is! String || json['title'] is! String) return null;
    return AppNotification(
      id: json['id'] as String,
      area: area,
      title: json['title'] as String,
      publishedAt: date,
      unread: json['unread'] == true,
      summary: json['summary'] is String ? json['summary'] as String : null,
    );
  }
}

class NotificationsController extends Notifier<List<AppNotification>> {
  static const limit = 50;

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  List<AppNotification> build() => _storedNotifications(_prefs);

  void _save(List<AppNotification> list) {
    state = list;
    unawaited(_prefs.setString(PrefKeys.notifications, jsonEncode(list.map((n) => n.toJson()).toList())));
  }

  /// Seçili alanlardaki yeni haberleri bildirim listesine ekler (bkz. [addNotifications]) ve eklenenleri döndürür.
  List<AppNotification> sync(List<NewsItem> items, DateTime now) {
    final added = addNotifications(_prefs, items, now);
    if (added.isNotEmpty) state = build();
    return added;
  }

  /// Arka planda eklenenler dahil, telefonda saklanan listeyi yeniden okur.
  void reload() => state = build();

  void markRead(String id) => _save([for (final n in state) n.id == id ? n.read() : n]);

  /// "Hepsi okundu".
  void markAllRead() => _save([for (final n in state) n.read()]);

  void clearRead() => _save(state.where((n) => n.unread).toList());
}

/// Bildirim listesinin sıralaması (telefonda saklanır): yeniden eskiye ya da eskiden yeniye.
class NotificationOrderController extends Notifier<bool> {
  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  /// true: yeniden eskiye.
  @override
  bool build() => _prefs.getString(PrefKeys.notificationOrder) != 'oldest';

  void set(bool newestFirst) {
    state = newestFirst;
    unawaited(_prefs.setString(PrefKeys.notificationOrder, newestFirst ? 'newest' : 'oldest'));
  }
}

final notificationOrderProvider = NotifierProvider<NotificationOrderController, bool>(NotificationOrderController.new);

/// Bildirim tercihleri (alan başına düzey, kritik açık uyarıları); bkz. [NotificationPrefs].
class NotificationPrefsController extends Notifier<NotificationPrefs> {
  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  NotificationPrefs build() => NotificationPrefs.read(_prefs);

  void setLevel(Area area, NotifyLevel level) => _save(state.withLevel(area, level));

  void setSecurityAlerts(bool value) => _save(state.withSecurityAlerts(value));

  /// "Tüm verileri sil": varsayılanlara dönülür.
  void reset() {
    state = const NotificationPrefs();
    unawaited(NotificationPrefs.clear(_prefs));
  }

  void _save(NotificationPrefs value) {
    state = value;
    unawaited(value.write(_prefs));
  }
}

final notificationPrefsProvider = NotifierProvider<NotificationPrefsController, NotificationPrefs>(
  NotificationPrefsController.new,
);

// ---------------------------------------------------------------------------
// Okuma geçmişi (son 20 haber; SQLite'ta, haberin tamamıyla)
// ---------------------------------------------------------------------------

@immutable
class HistoryEntry {
  const HistoryEntry({required this.item, required this.readAt});

  final NewsItem item;
  final DateTime readAt;

  static HistoryEntry? fromRecord(BookmarkRecord record) {
    try {
      final decoded = jsonDecode(record.payload);
      if (decoded is! Map<String, dynamic>) return null;
      return HistoryEntry(item: NewsItem.fromJson(decoded), readAt: record.savedAt);
    } catch (_) {
      return null;
    }
  }
}

class HistoryController extends AsyncNotifier<List<HistoryEntry>> {
  LocalStore get _store => ref.read(localStoreProvider);

  @override
  Future<List<HistoryEntry>> build() async {
    final records = await _store.records(UserList.history);
    return records.map(HistoryEntry.fromRecord).whereType<HistoryEntry>().take(historyLimit).toList();
  }

  /// Açılan haberi geçmişin başına ekler (aynı haber yeniden okunursa öne taşınır).
  Future<void> add(NewsItem item) async {
    final entry = HistoryEntry(item: item, readAt: ref.read(clockProvider)());
    final current = state.value ?? const <HistoryEntry>[];
    state = AsyncData([entry, ...current.where((e) => e.item.id != item.id)].take(historyLimit).toList());
    await _store.saveRecord(
      UserList.history,
      BookmarkRecord(
        key: BookmarkRecord.keyFor(BookmarkKind.news, item.id),
        kind: BookmarkKind.news,
        payload: jsonEncode(item.toJson()),
        savedAt: entry.readAt,
      ),
    );
  }

  Future<void> clear() async {
    state = const AsyncData([]);
    await _store.clearList(UserList.history);
  }
}

final historyProvider = AsyncNotifierProvider<HistoryController, List<HistoryEntry>>(HistoryController.new);

final notificationsProvider = NotifierProvider<NotificationsController, List<AppNotification>>(
  NotificationsController.new,
);

List<AppNotification> _storedNotifications(SharedPreferences prefs) {
  final raw = prefs.getString(PrefKeys.notifications);
  if (raw == null) return const [];
  try {
    final list = jsonDecode(raw);
    if (list is! List<dynamic>) return const [];
    return list.map(AppNotification.fromJson).whereType<AppNotification>().toList();
  } catch (_) {
    return const [];
  }
}

/// Seçili alanlardaki ve kendi alanlarındaki (hiç alan seçilmemişse bütün alanlardaki) yeni haber ve yazıları (son 48
/// saat) okunmamış bildirim olarak listeye ekler ve eklenenleri döndürür. İlk denetimde yalnızca en yeni 5 kayıt eklenir (geçmiş birikmiş
/// haberler bildirim yağmuruna dönüşmesin), sonra her denetimde en fazla 30. Liste 50 kayıtla sınırlıdır; bir kez
/// bildirilen haber, listeden silinse de yeniden eklenmez. Uygulama ve arka plan görevi bunu birlikte kullanır.
List<AppNotification> addNotifications(SharedPreferences prefs, List<NewsItem> items, DateTime now) {
  final notified = (prefs.getStringList(PrefKeys.notifiedIds) ?? const <String>[]).toSet();
  final firstRun = !prefs.containsKey(PrefKeys.notifiedIds);
  final stored = prefs.getStringList(PrefKeys.interests);
  final interests = stored == null ? Area.defaultInterests : stored.map(Area.fromId).whereType<Area>().toList();
  // Kendi alanlarının haberleri de bildirilir (bildirim düzeyi haberin kendi alanınınkidir; varsayılan "Önemli").
  final custom = [for (final a in readCustomAreas(prefs)) TopicMatcher(a)];
  final choice = NotificationPrefs.read(prefs);
  final candidates = items
      .where(
        (n) =>
            n.readable &&
            now.difference(n.publishedAt).inHours < 48 &&
            !notified.contains(n.id) &&
            ((interests.isEmpty && custom.isEmpty) || interests.contains(n.area) || custom.any((m) => m.matches(n))),
      )
      .toList();
  // Bildirim tercihine uymayan haberler (ör. "Önemli" seçili alanın sıradan haberi) "değerlendirildi" sayılır:
  // tercih sonradan "Tümü" yapılırsa son iki günün haberleri topluca bildirilmez.
  final skipped = candidates.where((n) => !choice.wants(n)).map((n) => n.id).toList();
  final fresh = candidates.where(choice.wants).toList()
    // Kritik güvenlik açığı uyarıları (Siber Güvenlik'i seçenlere) önce bildirilir; sonra en yeni haberler.
    ..sort((a, b) {
      final alertA = a.id.startsWith('cve-');
      final alertB = b.id.startsWith('cve-');
      if (alertA != alertB) return alertA ? -1 : 1;
      return b.publishedAt.compareTo(a.publishedAt);
    });
  if (fresh.isEmpty) {
    if (firstRun || skipped.isNotEmpty) {
      unawaited(prefs.setStringList(PrefKeys.notifiedIds, [...skipped, ...notified].take(notifiedLimit).toList()));
    }
    return const [];
  }
  final added = fresh
      .take(firstRun ? 5 : 30)
      .map(
        (n) => AppNotification(
          id: n.id,
          area: n.area!,
          title: n.title,
          publishedAt: n.publishedAt,
          unread: true,
          summary: n.summaryTr,
        ),
      )
      .toList();
  // İlk denetimde eklenmeyen eski haberler de "bildirildi" sayılır; sonraki denetimde topluca gelmezler.
  final seen = firstRun ? fresh.map((n) => n.id) : added.map((n) => n.id);
  final list = [...added, ..._storedNotifications(prefs)].take(NotificationsController.limit).toList();
  unawaited(prefs.setString(PrefKeys.notifications, jsonEncode(list.map((n) => n.toJson()).toList())));
  unawaited(prefs.setStringList(PrefKeys.notifiedIds, [...seen, ...skipped, ...notified].take(notifiedLimit).toList()));
  return added;
}

/// Saklanan "bildirildi/değerlendirildi" kimliklerinin sınırı. İki günlük pencerede (seçili alanların bütün haberleri
/// ve atlananlar) bu sınır aşılmamalı; aşılırsa eski bir haber yeniden bildirilebilirdi.
const notifiedLimit = 2000;

// ---------------------------------------------------------------------------
// Ekran durumu (oturum boyunca)
// ---------------------------------------------------------------------------

class _Value<T> extends Notifier<T> {
  _Value(this._initial);

  final T _initial;

  @override
  T build() => _initial;

  void set(T value) => state = value;
}

final homeTabProvider = NotifierProvider<_Value<HomeTab>, HomeTab>(() => _Value(HomeTab.forYou));

@immutable
class FeedFilter {
  const FeedFilter({this.time = TimeFilter.all, this.sort = SortOrder.recommended, this.areas = const {}});

  final TimeFilter time;
  final SortOrder sort;

  /// Yalnızca kaydedilenler filtresinde.
  final Set<Area> areas;

  bool get active => time != TimeFilter.all || sort != SortOrder.recommended || areas.isNotEmpty;
}

final homeFilterProvider = NotifierProvider<_Value<FeedFilter>, FeedFilter>(() => _Value(const FeedFilter()));
final hubFilterProvider = NotifierProvider<_Value<FeedFilter>, FeedFilter>(() => _Value(const FeedFilter()));
final savedFilterProvider = NotifierProvider<_Value<FeedFilter>, FeedFilter>(() => _Value(const FeedFilter()));

/// Okuma modu bir haberden diğerine korunur.
final readingModeProvider = NotifierProvider<_Value<ReadingMode>, ReadingMode>(() => _Value(ReadingMode.simple));

enum AppTab { home, explore, saved, settings }

@immutable
class NavState {
  const NavState({this.tab = AppTab.home, this.details = const [], this.hubArea, this.hubCustom, this.hubTab = 0});

  final AppTab tab;

  /// Açık haberler (en üstteki gösterilir). Benzer haberlerden açılan haber yığına eklenir; "Geri" bir öncekine döner.
  final List<NewsItem> details;

  /// Keşfet'te açık alan sayfası.
  final Area? hubArea;

  /// Keşfet'te açık kendi alanı sayfası (alan kimliği; bkz. [CustomArea.id]).
  final String? hubCustom;
  final int hubTab;

  /// Keşfet'te bir alan sayfası (sabit ya da kendi alanı) açık mı?
  bool get hubOpen => hubArea != null || hubCustom != null;

  /// Gösterilen haber; null ise sekme gösterilir.
  NewsItem? get detail => details.isEmpty ? null : details.last;

  NavState copyWith({
    AppTab? tab,
    List<NewsItem>? details,
    Area? Function()? hubArea,
    String? Function()? hubCustom,
    int? hubTab,
  }) => NavState(
    tab: tab ?? this.tab,
    details: details ?? this.details,
    hubArea: hubArea != null ? hubArea() : this.hubArea,
    hubCustom: hubCustom != null ? hubCustom() : this.hubCustom,
    hubTab: hubTab ?? this.hubTab,
  );
}

class NavController extends Notifier<NavState> {
  /// Yığında tutulan en fazla haber.
  static const maxDetails = 12;

  @override
  NavState build() => const NavState();

  /// Alt menüden sekme seçimi: açık haberler kapanır; Keşfet'e dönüşte alan sayfası kapanır.
  void selectTab(AppTab tab) => state = NavState(tab: tab);

  void openDetail(NewsItem item) {
    if (state.detail?.id == item.id) return;
    final stack = [...state.details.where((d) => d.id != item.id), item];
    state = state.copyWith(details: stack.length > maxDetails ? stack.sublist(stack.length - maxDetails) : stack);
  }

  /// Bir önceki habere ya da sekmeye döner.
  void closeDetail() {
    if (state.details.isEmpty) return;
    state = state.copyWith(details: state.details.sublist(0, state.details.length - 1));
  }

  /// Bütün açık haberleri kapatır.
  void closeAllDetails() => state = state.copyWith(details: const []);

  void openHub(Area area, {int tab = 0}) =>
      state = state.copyWith(tab: AppTab.explore, hubArea: () => area, hubCustom: () => null, hubTab: tab);

  /// Kendi alanının sayfası (Keşfet → Kendi alanlarınız).
  void openCustomHub(String id) =>
      state = state.copyWith(tab: AppTab.explore, hubArea: () => null, hubCustom: () => id, hubTab: 0);

  void selectHubTab(int index) => state = state.copyWith(hubTab: index);

  void closeHub() => state = state.copyWith(hubArea: () => null, hubCustom: () => null, hubTab: 0);
}

final navProvider = NotifierProvider<NavController, NavState>(NavController.new);

/// Ekranın üstünde beliren kısa bilgi.
@immutable
class ToastMessage {
  const ToastMessage(this.text, this.serial);

  final String text;
  final int serial;
}

class ToastController extends Notifier<ToastMessage?> {
  int _serial = 0;

  @override
  ToastMessage? build() => null;

  void show(String text) => state = ToastMessage(text, ++_serial);

  void hide(int serial) {
    if (state?.serial == serial) state = null;
  }
}

final toastProvider = NotifierProvider<ToastController, ToastMessage?>(ToastController.new);
