import 'dart:math' as math;

import '../core/areas.dart';
import '../core/format.dart';
import '../data/models.dart';

/// Akış, alan sayfası ve kaydedilenlerdeki zaman filtresi.
enum TimeFilter {
  all('Tümü', null),
  hour('1 sa', 1),
  day('1 gün', 24),
  week('1 hafta', 168),
  month('1 ay', 720),
  year('1 yıl', 8760);

  const TimeFilter(this.label, this.maxHours);

  final String label;
  final int? maxHours;

  bool accepts(DateTime time, DateTime now) => maxHours == null || now.difference(time).inMinutes <= maxHours! * 60;
}

enum SortOrder {
  recommended('Önerilen'),
  newest('Yeniden eskiye'),
  oldest('Eskiden yeniye');

  const SortOrder(this.label);

  final String label;
}

enum HomeTab { forYou, all }

/// "Önerilen" sıralamanın puanı: önem, topluluk ilgisi ve yenilik birlikte.
double recommendScore(NewsItem item, DateTime now) {
  final hours = math.max(0, now.difference(item.publishedAt).inMinutes / 60);
  final importance = (item.importance ?? 3).toDouble();
  final community = math.log((item.points ?? 0) + 1) / math.ln10; // 0-3
  return importance * 6 + community * 3 - hours * 0.35;
}

List<NewsItem> sortItems(List<NewsItem> items, SortOrder order, DateTime now) {
  final list = [...items];
  switch (order) {
    case SortOrder.recommended:
      list.sort((a, b) => recommendScore(b, now).compareTo(recommendScore(a, now)));
    case SortOrder.newest:
      list.sort((a, b) => b.publishedAt.compareTo(a.publishedAt));
    case SortOrder.oldest:
      list.sort((a, b) => a.publishedAt.compareTo(b.publishedAt));
  }
  return list;
}

/// "Tümü" listeleri alan alan ya da puana göre değil, o an ne yayımlandıysa ona göre (en yeni en üstte) sıralanır;
/// kullanıcı filtreden "Eskiden yeniye"yi seçerse o uygulanır.
SortOrder chronological(SortOrder sort) => sort == SortOrder.recommended ? SortOrder.newest : sort;

/// Ana akış: "Sizin İçin" seçili alanlardan ve kendi alanlarından ([custom]; önerilen sırayla), "Tümü" bütün
/// alanlardan (en yeniden eskiye); zaman filtresi ve sıralama uygulanır.
List<NewsItem> homeFeed(
  List<NewsItem> items, {
  required HomeTab tab,
  required List<Area> interests,
  required TimeFilter time,
  required SortOrder sort,
  required DateTime now,
  bool Function(NewsItem item)? custom,
}) {
  final filtered = items.where((item) {
    if (!time.accepts(item.publishedAt, now)) return false;
    return tab == HomeTab.all || interests.contains(item.area) || (custom != null && custom(item));
  }).toList();
  return sortItems(filtered, tab == HomeTab.all ? chronological(sort) : sort, now);
}

/// "Şu an popüler": son üç günün haberleri önem ve topluluk ilgisine göre.
List<NewsItem> popular(List<NewsItem> items, DateTime now) {
  double score(NewsItem n) {
    final hours = math.max(0, now.difference(n.publishedAt).inMinutes / 60);
    final community = math.log((n.points ?? 0) + (n.comments ?? 0) + 1) / math.ln10;
    return (n.importance ?? 3) * 10 +
        community * 6 +
        (hours < 24
            ? 8
            : hours < 48
            ? 4
            : 0);
  }

  final recent = items.where((n) => now.difference(n.publishedAt).inHours < 72).toList();
  final pool = recent.length >= 5 ? recent : items;
  return [...pool]..sort((a, b) => score(b).compareTo(score(a)));
}

class TrendTopic {
  const TrendTopic({required this.area, required this.name, required this.summary, required this.count});

  final Area area;
  final String name;
  final String summary;
  final int count;
}

/// "Gündemdeki Konular": son yedi günde en çok gelişme olan alt başlıklar. Alt başlık alanıyla birlikte sayılır:
/// aynı ad iki alanda bulunabilir (ör. "Paketler").
List<TrendTopic> trendingTopics(List<NewsItem> items, Weekly weekly, DateTime now) {
  final byTopic = <(Area, String), List<NewsItem>>{};
  for (final item in items) {
    final name = item.subtopic;
    final area = item.area;
    if (name == null || area == null || !isSubtopicOf(area, name)) continue;
    if (now.difference(item.publishedAt).inDays >= 7) continue;
    byTopic.putIfAbsent((area, name), () => []).add(item);
  }
  final topics = byTopic.entries.map((e) {
    final (area, name) = e.key;
    final list = e.value..sort((a, b) => b.publishedAt.compareTo(a.publishedAt));
    final summary = weekly.topicSummary(area, name) ?? list.first.title;
    return TrendTopic(area: area, name: name, summary: summary, count: list.length);
  }).toList();
  topics.sort((a, b) {
    final byCount = b.count.compareTo(a.count);
    if (byCount != 0) return byCount;
    return Area.topicOrder.indexOf(a.area).compareTo(Area.topicOrder.indexOf(b.area));
  });
  return topics;
}

/// Alan sayfasının bir sekmesi: [subtopic] null ise ("Tümü") alanın bütün haberleri ve yazıları, değilse yalnızca o
/// alanda o alt başlığı anlatan haberler. Sekmelerde en güncel olan en üsttedir (filtreden "Eskiden yeniye"
/// seçilebilir).
List<NewsItem> hubItems(
  List<NewsItem> items, {
  required Area area,
  required String? subtopic,
  required TimeFilter time,
  required SortOrder sort,
  required DateTime now,
}) {
  final filtered = items
      .where((n) => n.area == area && (subtopic == null || n.subtopic == subtopic) && time.accepts(n.publishedAt, now))
      .toList();
  return sortItems(filtered, chronological(sort), now);
}

final _wordSplit = RegExp(r"[^\p{L}\p{N}]+", unicode: true);

/// Başlıktaki anlamlı kelimeler (4 harf ve üstü, küçük harfle).
Set<String> _titleWords(NewsItem item) => {
  for (final w in Fmt.lower(item.title).split(_wordSplit))
    if (w.length >= 4) w,
};

Set<String> _topics(NewsItem item) {
  final raw = item.raw['topics'];
  return {
    if (raw is List)
      for (final t in raw)
        if (t is String && t.trim().isNotEmpty) Fmt.lower(t.trim()),
  };
}

/// Haberin altındaki "Benzer Haberler": aynı alt başlık, ortak konu etiketleri, ortak kavramlar ve başlıktaki ortak
/// kelimelere göre puanlanır; yeni haberler hafifçe öne çıkar. Yeterli benzer haber yoksa aynı alanın en yeni
/// haberleriyle tamamlanır.
List<NewsItem> relatedItems(NewsItem item, List<NewsItem> all, DateTime now, {int limit = 5}) {
  final topics = _topics(item);
  final terms = item.content?.terms.keys.toSet() ?? const <String>{};
  final words = _titleWords(item);
  final scored = <(NewsItem, double)>[];
  for (final other in all) {
    if (other.id == item.id || !other.readable) continue;
    var score = 0.0;
    if (item.subtopic != null && other.subtopic == item.subtopic && other.area == item.area) score += 4;
    if (item.area != null && other.area == item.area) score += 2;
    score += 2.5 * _topics(other).intersection(topics).length;
    score += 1.5 * (other.content?.terms.keys.toSet().intersection(terms).length ?? 0);
    score += 1.0 * _titleWords(other).intersection(words).length;
    if (score < 3) continue;
    final ageDays = math.max(0, now.difference(other.publishedAt).inHours / 24);
    score += math.max(0, 1.5 - ageDays * 0.2);
    scored.add((other, score));
  }
  scored.sort((a, b) => b.$2.compareTo(a.$2));
  final out = [for (final s in scored.take(limit)) s.$1];
  if (out.length < limit && item.area != null) {
    final taken = {item.id, ...out.map((n) => n.id)};
    final fill = all.where((n) => n.readable && n.area == item.area && !taken.contains(n.id)).toList()
      ..sort((a, b) => b.publishedAt.compareTo(a.publishedAt));
    out.addAll(fill.take(limit - out.length));
  }
  return out;
}
