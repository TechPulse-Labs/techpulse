import 'dart:math' as math;

import '../core/areas.dart';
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

/// Ana akış: "Sizin İçin" seçili alanlardan, "Tümü" bütün alanlardan; zaman filtresi ve sıralama uygulanır.
List<NewsItem> homeFeed(
  List<NewsItem> items, {
  required HomeTab tab,
  required List<Area> interests,
  required TimeFilter time,
  required SortOrder sort,
  required DateTime now,
}) {
  final filtered = items.where((item) {
    final topicMatch = tab == HomeTab.all || (interests.isNotEmpty && interests.contains(item.area));
    return topicMatch && time.accepts(item.publishedAt, now);
  }).toList();
  return sortItems(filtered, sort, now);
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

/// "Gündemdeki Konular": son yedi günde en çok gelişme olan alt başlıklar.
List<TrendTopic> trendingTopics(List<NewsItem> items, Weekly weekly, DateTime now) {
  final byName = <String, List<NewsItem>>{};
  for (final item in items) {
    final name = item.subtopic;
    if (name == null || item.area == null || areaOfSubtopic(name) != item.area) continue;
    if (now.difference(item.publishedAt).inDays >= 7) continue;
    byName.putIfAbsent(name, () => []).add(item);
  }
  final topics = byName.entries.map((e) {
    final list = e.value..sort((a, b) => b.publishedAt.compareTo(a.publishedAt));
    final summary = weekly.topics[e.key] ?? list.first.title;
    return TrendTopic(area: list.first.area!, name: e.key, summary: summary, count: list.length);
  }).toList();
  topics.sort((a, b) {
    final byCount = b.count.compareTo(a.count);
    if (byCount != 0) return byCount;
    return Area.topicOrder.indexOf(a.area).compareTo(Area.topicOrder.indexOf(b.area));
  });
  return topics;
}

/// Alan sayfasının bir sekmesi: alanın o alt başlığındaki haberler.
List<NewsItem> hubItems(
  List<NewsItem> items, {
  required Area area,
  required String subtopic,
  required TimeFilter time,
  required SortOrder sort,
  required DateTime now,
}) {
  final filtered = items
      .where((n) => n.area == area && n.subtopic == subtopic && time.accepts(n.publishedAt, now))
      .toList();
  return sortItems(filtered, sort, now);
}
