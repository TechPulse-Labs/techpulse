import '../core/format.dart';
import '../data/models.dart';

/// Keşfet araması: haberler, yazılar ve alan sayfalarındaki bütün veriler (modeller, makaleler, açıklar, sürümler,
/// veri setleri, oyunlar, kesintiler, OWASP) aynı kurallarla aranır.
///
/// - Büyük/küçük harf ve Türkçe karakter farkı gözetilmez ("guvenlik" → "Güvenlik").
/// - Sorgudaki her kelime kayıtta geçmelidir (kelime sırası önemsizdir).
/// - Başlığında geçen kayıt, yalnızca açıklamasında geçenden önce gelir; eşitlikte özgün sıra korunur.
abstract final class Search {
  static const _fold = {'ç': 'c', 'ğ': 'g', 'ı': 'i', 'ö': 'o', 'ş': 's', 'ü': 'u', 'â': 'a', 'î': 'i', 'û': 'u'};

  /// Karşılaştırma için sadeleştirilmiş metin: küçük harf, Türkçe harfler Latin karşılıklarıyla.
  static String normalize(String text) {
    final lower = Fmt.lower(text);
    final out = StringBuffer();
    for (final rune in lower.runes) {
      final ch = String.fromCharCode(rune);
      out.write(_fold[ch] ?? ch);
    }
    return out.toString();
  }

  /// Sorgunun kelimeleri (boşluklarla ayrılmış, sadeleştirilmiş).
  static List<String> tokens(String query) =>
      normalize(query).split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList(growable: false);

  /// [primary] (başlık, ad) ve [secondary] (açıklama, etiketler) alanlarına göre arar; eşleşmeyenleri atar.
  static List<T> run<T>(
    Iterable<T> items,
    List<String> tokens, {
    required String Function(T item) primary,
    String Function(T item)? secondary,
  }) {
    if (tokens.isEmpty) return const [];
    final hits = <(T, int, int)>[];
    var index = 0;
    for (final item in items) {
      final first = normalize(primary(item));
      final all = secondary == null ? first : '$first\n${normalize(secondary(item))}';
      if (tokens.every(all.contains)) {
        final score = tokens.every(first.contains) ? 2 : 1;
        hits.add((item, score, index));
      }
      index++;
    }
    hits.sort((a, b) {
      final byScore = b.$2.compareTo(a.$2);
      return byScore != 0 ? byScore : a.$3.compareTo(b.$3);
    });
    return [for (final h in hits) h.$1];
  }

  /// Haber ve yazılar: başlık (Türkçe ve özgün) önce; özet, konu etiketleri, alt başlık, alan ve kaynak adı da aranır.
  /// Aynı önemdeki sonuçlar en yeniden eskiye sıralanır.
  static List<NewsItem> news(List<NewsItem> items, String query) {
    final sorted = items.where((n) => n.readable).toList()..sort((a, b) => b.publishedAt.compareTo(a.publishedAt));
    return run(
      sorted,
      tokens(query),
      primary: (n) => '${n.title}\n${n.titleOriginal}',
      secondary: (n) {
        final topics = n.raw['topics'];
        return [
          n.desc,
          if (topics is List) ...topics.whereType<String>(),
          n.subtopic ?? '',
          n.area?.label ?? '',
          n.sourceName,
          if (n.isArticle) 'yazı',
        ].join('\n');
      },
    );
  }
}
