import 'dart:convert';

import '../core/areas.dart';
import '../core/format.dart';

/// Veri hattının ürettiği JSON'un Dart karşılıkları (pipeline/src/types.ts ile aynı alan adları).
/// Ayrıştırma hoşgörülüdür: eksik veya hatalı bir alan uygulamayı çökertmez, varsayılan değer alır;
/// zorunlu alanı olmayan kayıt listeden atlanır.

String _str(Object? value, [String fallback = '']) {
  if (value is String) return value;
  if (value == null) return fallback;
  return value.toString();
}

String? _strOrNull(Object? value) {
  if (value is String && value.trim().isNotEmpty) return value.trim();
  return null;
}

int? _intOrNull(Object? value) {
  if (value == null) return null;
  if (value is num) return value.toInt();
  return int.tryParse(_str(value));
}

DateTime? _date(Object? value) => value is String ? DateTime.tryParse(value)?.toLocal() : null;

List<String> _strings(Object? value) =>
    value is List<dynamic> ? value.whereType<String>().where((s) => s.trim().isNotEmpty).toList() : const [];

/// Türkçe metin listesi ([plainTr] uygulanmış).
List<String> _trTexts(Object? value) => _strings(value).map(plainTr).toList();

String _required(Map<String, dynamic> json, String key) {
  final value = _strOrNull(json[key]);
  if (value == null) throw FormatException('Eksik alan: $key');
  return value;
}

final RegExp _sentenceEnd = RegExp('[.!?…:;"”’\')\\]]\$');
final RegExp _listLine = RegExp(r'^[^:]{2,40}: ');
final RegExp _startsLower = RegExp('^[\'"‘“(]?\\p{Ll}', unicode: true);
final RegExp _schemaKey = RegExp(r'^[a-z]+(?:_[a-z]+)+$');

/// Paragraf cümle ortasında bitiyor mu? Liste satırları ("• ...", "Risk Seviyesi: Yüksek") bitmiş sayılır.
bool _endsMidSentence(String paragraph) {
  final text = paragraph.trim();
  if (text.isEmpty || text.startsWith('•') || _listLine.hasMatch(text)) return false;
  return !_sentenceEnd.hasMatch(text);
}

/// En fazla altı kelimelik, cümle sonu noktalaması olmayan kısa parça (ör. "shadow copy").
bool _isFragment(String paragraph) {
  final text = paragraph.trim();
  return text.isNotEmpty && text.split(RegExp(r'\s+')).length <= 6 && !RegExp(r'[.!?…]$').hasMatch(text);
}

/// Yapay zekâ editörü ara sıra bir cümleyi, içindeki tırnaklı bir ifadenin çevresinden bölüp ayrı paragraflar
/// yazıyordu ("… bilinen bir açık kaynak projesinin" / "shadow copy" / "türeviyse, …"); cümle ekranda üç paragrafa
/// bölünüyordu. Cümle ortasında biten paragraf sonrakiyle birleştirilir, aradaki kısa parça tek tırnak içine alınır.
/// Veri hattı da aynı düzeltmeyi yapar (pipeline/src/content.ts repairParagraphs); bu, telefonda önbellekte duran ve
/// arşivden açılan eski haberler için.
List<String> repairParagraphs(List<String> paragraphs) {
  final list = paragraphs.where((p) => !_schemaKey.hasMatch(p.trim())).toList();
  final out = <String>[];
  var i = 0;
  while (i < list.length) {
    var current = list[i];
    i++;
    while (i < list.length && _endsMidSentence(current)) {
      final next = list[i];
      final after = i + 1 < list.length ? list[i + 1] : null;
      if (_isFragment(next) && after != null && _startsLower.hasMatch(after.trim())) {
        current = "${current.trimRight()} '${next.trim()}' ${after.trimLeft()}";
        i += 2;
      } else if (_startsLower.hasMatch(next.trim()) || (_isFragment(next) && i == list.length - 1)) {
        current = '${current.trimRight()} ${next.trimLeft()}';
        i += 1;
      } else {
        break;
      }
    }
    out.add(current);
  }
  return out;
}

/// Metindeki işaretli bir kavrama dokununca açılan kart.
class Term {
  const Term({required this.tag, required this.title, required this.desc, required this.example, this.tr});

  factory Term.fromJson(Map<String, dynamic> json) => Term(
    tag: plainTr(_strOrNull(json['tag']) ?? 'KAVRAM REHBERİ'),
    title: plainTr(_str(json['title'])),
    desc: plainTr(_str(json['desc'])),
    example: plainTr(_str(json['example'])),
    tr: plainTrOrNull(_strOrNull(json['tr'])),
  );

  final String tag;
  final String title;
  final String desc;

  /// "Pratikte Ne İşe Yarar?"
  final String example;

  /// Kavram İngilizce kullanılıyorsa Türkçe karşılığı (ör. hardening → "sıkılaştırma"); yoksa null.
  final String? tr;

  Map<String, dynamic> toJson() => {'tag': tag, 'title': title, 'desc': desc, 'example': example, 'tr': ?tr};
}

class ContentSection {
  const ContentSection({required this.heading, required this.paragraphs});

  factory ContentSection.fromJson(Map<String, dynamic> json) => ContentSection(
    heading: plainTr(_str(json['heading']).trim()),
    paragraphs: repairParagraphs(_trTexts(json['paragraphs'])),
  );

  final String heading;
  final List<String> paragraphs;

  Map<String, dynamic> toJson() => {'heading': heading, 'paragraphs': paragraphs};
}

/// Bir okuma modunun metni: "Özet" paragrafı ve ayrıntı bölümleri.
class ModeText {
  const ModeText({required this.overview, required this.sections});

  static ModeText? fromJson(Object? value) {
    if (value is! Map<String, dynamic>) return null;
    final overview = plainTr(_str(value['overview']).trim());
    final sections = (value['sections'] is List<dynamic> ? value['sections'] as List<dynamic> : const [])
        .whereType<Map<String, dynamic>>()
        .map(ContentSection.fromJson)
        .where((s) => s.paragraphs.isNotEmpty)
        .toList();
    if (overview.isEmpty && sections.isEmpty) return null;
    return ModeText(overview: overview, sections: sections);
  }

  final String overview;
  final List<ContentSection> sections;

  /// Paragraflar sırayla (özet paragrafı 0. paragraftır).
  List<String> get paragraphs => [if (overview.isNotEmpty) overview, for (final s in sections) ...s.paragraphs];

  int get wordCount => paragraphs.map(stripMarks).join(' ').split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;

  /// Okuma süresi (dakika; dakikada ~180 kelime).
  int get minutes => (wordCount / 180).round().clamp(1, 99);

  Map<String, dynamic> toJson() => {'overview': overview, 'sections': sections.map((s) => s.toJson()).toList()};
}

/// [[anahtar|metin]] işaretlerini düz metne çevirir.
String stripMarks(String text) => text.replaceAllMapped(kTermMark, (m) => m.group(2)!);

final RegExp kTermMark = RegExp(r'\[\[([^\[\]|\n]{1,80})\|([^\[\]|\n]{1,120})\]\]');

/// Haberin uygulamada okunan metni.
class ArticleContent {
  const ArticleContent({
    required this.basis,
    required this.simple,
    required this.technical,
    required this.background,
    required this.terms,
  });

  static ArticleContent? fromJson(Object? value) {
    if (value is! Map<String, dynamic>) return null;
    final simple = ModeText.fromJson(value['simple']);
    if (simple == null) return null;
    final rawTerms = value['terms'];
    final terms = <String, Term>{};
    if (rawTerms is Map<String, dynamic>) {
      for (final entry in rawTerms.entries) {
        if (entry.value is Map<String, dynamic>) {
          terms[plainTr(entry.key)] = Term.fromJson(entry.value as Map<String, dynamic>);
        }
      }
    }
    return ArticleContent(
      basis: _str(value['basis'], 'full'),
      simple: simple,
      technical: ModeText.fromJson(value['technical']),
      background: plainTr(_str(value['background']).trim()),
      terms: terms,
    );
  }

  final String basis;
  final ModeText simple;
  final ModeText? technical;

  /// "Olayın Arka Planı"
  final String background;
  final Map<String, Term> terms;

  Map<String, dynamic> toJson() => {
    'basis': basis,
    'simple': simple.toJson(),
    'technical': technical?.toJson(),
    'background': background,
    'terms': {for (final e in terms.entries) e.key: e.value.toJson()},
  };
}

class NewsItem {
  const NewsItem({
    required this.id,
    required this.url,
    required this.sourceName,
    required this.publishedAt,
    required this.titleOriginal,
    required this.titleTr,
    required this.summaryTr,
    required this.excerptOriginal,
    required this.area,
    required this.subtopic,
    required this.imageUrl,
    required this.importance,
    required this.points,
    required this.comments,
    required this.content,
    required this.hidden,
    required this.raw,
  });

  factory NewsItem.fromJson(Map<String, dynamic> json) {
    return NewsItem(
      id: _required(json, 'id'),
      url: _str(json['url']),
      sourceName: plainTr(_str(json['sourceName'], 'Kaynak')),
      publishedAt: _date(json['publishedAt']) ?? DateTime.fromMillisecondsSinceEpoch(0),
      titleOriginal: _str(json['titleOriginal']).trim(),
      titleTr: plainTrOrNull(_strOrNull(json['titleTr'])),
      summaryTr: plainTrOrNull(_strOrNull(json['summaryTr'])),
      excerptOriginal: _str(json['excerptOriginal']).trim(),
      area: Area.fromId(json['area']),
      subtopic: _strOrNull(json['subtopic']),
      imageUrl: _strOrNull(json['imageUrl']),
      importance: _intOrNull(json['importance']),
      points: _intOrNull(json['points']),
      comments: _intOrNull(json['comments']),
      content: ArticleContent.fromJson(json['content']),
      hidden: json['hidden'] == true,
      raw: json,
    );
  }

  final String id;
  final String url;
  final String sourceName;
  final DateTime publishedAt;
  final String titleOriginal;
  final String? titleTr;
  final String? summaryTr;
  final String excerptOriginal;
  final Area? area;
  final String? subtopic;
  final String? imageUrl;
  final int? importance;
  final int? points;
  final int? comments;
  final ArticleContent? content;
  final bool hidden;

  /// Kaydedilenlerde saklanmak üzere kaydın özgün JSON'u.
  final Map<String, dynamic> raw;

  String get title => titleTr ?? titleOriginal;

  /// Kartta başlığın altındaki açıklama.
  String get desc => summaryTr ?? excerptOriginal;

  /// Uygulamada gösterilebilir mi? (Alanı ve metni olan, gizlenmemiş haber.)
  bool get readable => !hidden && area != null && content != null;

  /// Haber değil yazı mı (blog yazısı, rehber, inceleme)? Alan sayfasının "Yazılar" sekmesinde listelenir.
  bool get isArticle => raw['format'] == 'article';

  /// Önemli haber mi? (Bildirimlerin "Önemli" düzeyi.) Yapay zekâ editörünün önem puanı 5 (sektörü etkileyen büyük
  /// gelişme) ya da haber sitesi veya resmî kaynakta 4 (geniş kitleyi ilgilendiren haber). Topluluk yazıları (DEV,
  /// Medium, kişisel bloglar) 4 puanla önemli sayılmaz.
  bool get isImportant {
    final score = importance ?? 0;
    return score >= 5 || (score >= 4 && raw['sourceKind'] != 'community');
  }

  /// Arşiv kartı mı? (Metni yok; açılınca o günün arşiv dosyasından okunur. Bkz. [archiveCardsProvider].)
  bool get isArchivedCard => raw['archived'] == true;

  Map<String, dynamic> toJson() => raw;

  /// Yedekten geri yüklenen, metni olmayan kayıt için en az bilgiyle bir haber.
  factory NewsItem.minimal({required String id, required String title, Area? area}) => NewsItem.fromJson({
    'id': id,
    'url': '',
    'sourceName': 'TechPulse',
    'titleOriginal': title,
    'titleTr': title,
    'area': area?.name,
  });
}

class Feed<T> {
  const Feed({required this.generatedAt, required this.items});

  final DateTime? generatedAt;
  final List<T> items;

  /// `{"schemaVersion":1,"generatedAt":"…","items":[…]}` biçimini ayrıştırır.
  /// Ayrıştırılamayan tek tek kayıtlar atlanır; zarfın kendisi bozuksa hata fırlatır.
  static Feed<T> parse<T>(String body, T Function(Map<String, dynamic>) fromJson) {
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) throw const FormatException('Beklenmeyen veri biçimi');
    final items = decoded['items'];
    if (items is! List<dynamic>) throw const FormatException('Kayıt listesi bulunamadı');
    final parsed = <T>[];
    for (final item in items) {
      if (item is! Map<String, dynamic>) continue;
      try {
        parsed.add(fromJson(item));
      } catch (_) {
        // Hatalı tek bir kayıt bütün listeyi bozmasın.
      }
    }
    return Feed(generatedAt: _date(decoded['generatedAt']), items: parsed);
  }
}

/// "Bu Hafta Ne Değişti?" kartının alan özetleri ve gündemdeki konuların kısa açıklamaları.
class AreaBrief {
  const AreaBrief({required this.badge, required this.detail});

  final String badge;
  final String detail;
}

class Weekly {
  const Weekly({required this.generatedAt, required this.areas, required this.topics});

  static const empty = Weekly(generatedAt: null, areas: {}, topics: {});

  factory Weekly.parse(String body) {
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) throw const FormatException('Beklenmeyen veri biçimi');
    final areas = <Area, AreaBrief>{};
    final rawAreas = decoded['areas'];
    if (rawAreas is Map<String, dynamic>) {
      for (final entry in rawAreas.entries) {
        final area = Area.fromId(entry.key);
        final value = entry.value;
        if (area == null || value is! Map<String, dynamic>) continue;
        final badge = plainTr(_str(value['badge']).trim());
        final detail = plainTr(_str(value['detail']).trim());
        if (badge.isNotEmpty && detail.isNotEmpty) areas[area] = AreaBrief(badge: badge, detail: detail);
      }
    }
    final topics = <String, String>{};
    final rawTopics = decoded['topics'];
    if (rawTopics is Map<String, dynamic>) {
      for (final entry in rawTopics.entries) {
        final summary = _strOrNull(entry.value);
        if (summary != null) topics[entry.key] = plainTr(summary);
      }
    }
    return Weekly(generatedAt: _date(decoded['generatedAt']), areas: areas, topics: topics);
  }

  final DateTime? generatedAt;
  final Map<Area, AreaBrief> areas;

  /// "alan/alt başlık" → gündemdeki konuların kısa özeti (ör. "software/Paketler"). Eski yayınlarda anahtar yalnızca
  /// alt başlığın adıdır.
  final Map<String, String> topics;

  /// Alt başlığın haftalık özeti (yoksa null).
  String? topicSummary(Area area, String name) => topics['${area.name}/$name'] ?? topics[name];
}
