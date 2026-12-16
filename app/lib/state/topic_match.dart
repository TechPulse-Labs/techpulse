import 'dart:isolate';

import '../data/models.dart';
import 'custom_areas.dart';

/// Kendi alanlarının haberlerle eşleştirilmesi.
///
/// Haberler sunucuda Türkçe yazıldığı için aranan metin Türkçedir: başlık, konu etiketleri, kavram kartlarının adları,
/// spot, iki okuma modunun "Özet" paragrafları, bölüm başlıkları ve "Olayın Arka Planı". Haberin uzun paragrafları
/// aranmaz: bir konunun yalnızca geçerken anıldığı haberler ("Node.js" ile kurulan bir aracın tanıtımı) alanı
/// doldurmasın diye. İngilizce özgün başlık da aranmaz ("React" ve "Swift" İngilizcede sıradan kelimelerdir).
///
/// Kurallar (canlı veriyle denendi):
/// - Büyük/küçük harf ve Türkçe harf farkı gözetilmez; kelime başından aranır ("kredisini" içinde "Redis" bulunmaz).
/// - Türkçe ekler tanınır: "Kubernetes'in", "veritabanlarında", "dronları", "açık kaynaklı", "robotiği". Ek olmayan
///   devam tutmaz: "Java" ile "JavaScript", "ajan" ile "ajansı" eşleşmez.
/// - Harften oluşan iki harflik terimler ("Go", "VR") yalnızca başlık, etiket ve kavram adlarında aranır.
/// - Başında "!" olan terim büyük/küçük harfe duyarlıdır ("!Meta" şirket, "meta veri" değil).
/// - Genel konular ([CustomArea.broad]) yalnızca başlık, etiket, kavram ve spotta aranır.
///
/// Arama kelime listeleri üzerinden yapılır (her haberin kelimeleri bir kez çıkarılıp sıralanır): ikiyüzü aşkın
/// önerinin binlerce haberde sayılması uzun metinlerde tek tek aramayla saniyeler sürüyordu.
class TopicMatcher {
  TopicMatcher._(this.area, this._key) : _terms = [for (final raw in area.terms) ?_Term.parse(raw)];

  /// Aynı alan için derlenmiş eşleştirici.
  factory TopicMatcher(CustomArea area) {
    final key = '${area.broad ? 1 : 0}\u0001${area.terms.join('\u0002')}';
    final cached = _cache[key];
    if (cached != null) return cached;
    if (_cache.length > 400) _cache.clear();
    return _cache[key] = TopicMatcher._(area, key);
  }

  static final _cache = <String, TopicMatcher>{};

  final CustomArea area;
  final String _key;
  final List<_Term> _terms;

  /// Bir haber için hesaplanan sonuçlar: aynı haber nesnesi tekrar sorulduğunda yeniden aranmaz (akış her
  /// yenilendiğinde haberler yeni nesnelerdir, sonuçlar da yeniden hesaplanır).
  static final _memo = Expando<Map<String, bool>>('topicMatch');

  /// Haber bu alanı anlatıyor mu?
  bool matches(NewsItem item) {
    final memo = _memo[item] ??= <String, bool>{};
    return memo[_key] ??= matchDoc(TopicDoc.of(item));
  }

  /// Listede bu alana giren haber sayısı.
  int count(Iterable<NewsItem> items) => items.where(matches).length;

  /// [TopicDoc] üzerinde arama (haber nesnesi olmadan, ör. ayrı isolate'taki sayım).
  bool matchDoc(TopicDoc doc) {
    for (final t in _terms) {
      if (t.inField(doc, TopicDoc.strongField)) return true;
    }
    for (final t in _terms) {
      if (!t.short && t.inField(doc, TopicDoc.mediumField)) return true;
    }
    if (area.broad) return false;
    for (final t in _terms) {
      if (!t.short && t.inField(doc, TopicDoc.bodyField)) return true;
    }
    return false;
  }
}

/// Bir haberin aranan metinleri: güçlü (başlık, konu etiketleri, kavram adları), orta (spot) ve özet (özet
/// paragrafları, bölüm başlıkları, arka plan). Her biri özgün ve sadeleştirilmiş (küçük harf, Türkçe harfler Latin)
/// hâliyle ve sıralı kelime listesiyle tutulur. Arşiv kartlarında metin olmadığı için yalnızca başlık, etiketler ve
/// spot vardır.
class TopicDoc {
  TopicDoc._(this.original, this.normalized) : tokens = [for (final text in normalized) _tokens(text)];

  factory TopicDoc.of(NewsItem item) => _docs[item] ??= TopicDoc.fromParts(topicParts(item));

  factory TopicDoc.fromParts(List<String> parts) =>
      TopicDoc._(List.unmodifiable(parts), List.unmodifiable(parts.map(foldTr)));

  static final _docs = Expando<TopicDoc>('topicDoc');

  static const strongField = 0;
  static const mediumField = 1;
  static const bodyField = 2;

  /// Alan sırasıyla güçlü, orta, özet metin.
  final List<String> original;
  final List<String> normalized;

  /// Her alanın sadeleştirilmiş metnindeki kelimeler, sıralı ve tekrarsız.
  final List<List<String>> tokens;

  static final _word = RegExp(r'[\p{L}\p{N}]+', unicode: true);

  static List<String> _tokens(String text) => ({for (final m in _word.allMatches(text)) m[0]!}.toList()..sort());

  /// [field] alanında [word] kelimesi aynen geçiyor mu?
  bool hasToken(int field, String word) {
    final list = tokens[field];
    final i = _lowerBound(list, word);
    return i < list.length && list[i] == word;
  }
}

/// [TopicDoc] alanları: güçlü, orta, özet (ayrı bir isolate'a gönderilebilsin diye düz metin).
List<String> topicParts(NewsItem item) {
  final content = item.content;
  final topics = item.raw['topics'];
  final strong = [
    item.titleTr ?? '',
    if (topics is List) ...topics.whereType<String>(),
    if (content != null)
      for (final term in content.terms.values) term.title,
  ].join('\n');
  final body = content == null
      ? ''
      : [
          for (final mode in [content.simple, ?content.technical]) ...[
            stripMarks(mode.overview),
            for (final s in mode.sections) s.heading,
          ],
          content.background,
        ].join('\n');
  return [strong, item.summaryTr ?? '', body];
}

int _lowerBound(List<String> list, String value) {
  var lo = 0;
  var hi = list.length;
  while (lo < hi) {
    final mid = (lo + hi) >> 1;
    if (list[mid].compareTo(value) < 0) {
      lo = mid + 1;
    } else {
      hi = mid;
    }
  }
  return lo;
}

/// Bir arama terimi (bkz. [TopicMatcher]).
class _Term {
  _Term._({
    required this.short,
    required this.turkish,
    required this.stems,
    required this.anchor,
    required this.re,
    required this.caseSensitive,
  });

  static _Term? parse(String raw) {
    final caseSensitive = raw.startsWith('!');
    final text = (caseSensitive ? raw.substring(1) : raw).trim();
    if (text.isEmpty) return null;
    final norm = foldTr(text).replaceAll(RegExp(r'\s+'), ' ');
    // Ön eleme kelimesi: terimin ilk kelimesi ("node.js" → "node", "yapay zeka ajan" → "yapay").
    final anchor = TopicDoc._word.firstMatch(norm)?[0];
    if (anchor == null) return null;
    final simple = !caseSensitive && RegExp(r'^[\p{L}\p{N}]+$', unicode: true).hasMatch(norm);
    final words = norm.split(' ');
    final last = words.last;
    final lettersOnly = RegExp(r'^[a-z]+$').hasMatch(norm);
    // Türkçe ek alabilecek terim: harfle biten, dört harf ve üstü (üç harflik kısaltmalar "API'nin" gibi kesme
    // işaretiyle ek alır; kesme işareti kelimeyi böldüğü için kelime aynen geçer).
    final turkish = !caseSensitive && RegExp(r'[a-z]$').hasMatch(last) && norm.length > 3;
    final stems = [last];
    // Ünsüz yumuşaması: "robotik" → "robotiği", "kaynak" → "kaynağı" (sadeleştirilmiş: "robotigi", "kaynagi").
    final soft = _softening[last[last.length - 1]];
    if (turkish && soft != null) stems.add('${last.substring(0, last.length - 1)}$soft');
    RegExp? re;
    if (caseSensitive) {
      final body = text.split(RegExp(r'\s+')).map(RegExp.escape).join(r'[\s\-]+');
      re = RegExp('$body(?:[\'’][\\p{L}\\p{N}]+)?', unicode: true);
    } else if (!simple) {
      final head = words.take(words.length - 1).map((w) => '${RegExp.escape(w)}[\\s\\-]+').join();
      final alternatives = stems.map(RegExp.escape).join('|');
      re = RegExp('$head($alternatives)((?:[\'’][\\p{L}\\p{N}]+)|[\\p{L}\\p{N}]*)', unicode: true);
    }
    return _Term._(
      short: lettersOnly && norm.length <= 2,
      turkish: turkish,
      stems: stems,
      anchor: anchor,
      re: re,
      caseSensitive: caseSensitive,
    );
  }

  static const _softening = {'k': 'g', 'p': 'b', 't': 'd'};

  /// Harften oluşan iki harflik terim: yalnızca güçlü metinde aranır.
  final bool short;
  final bool turkish;

  /// Son kelimenin gövdesi ve (varsa) yumuşamış hâli.
  final List<String> stems;

  /// Terimin ilk kelimesi (sadeleştirilmiş): ön eleme için.
  final String anchor;

  /// Birden çok kelimeli ya da noktalama içeren ("node.js", "c++") ve büyük/küçük harfe duyarlı terimler için;
  /// tek kelimelik terimler yalnızca kelime listesinden aranır.
  final RegExp? re;
  final bool caseSensitive;

  bool inField(TopicDoc doc, int field) {
    final re = this.re;
    if (re == null) return _tokenHit(doc.tokens[field]);
    // Ön eleme: ilk kelime o alanda geçmiyorsa düzenli ifade çalıştırılmaz. Terimin tek kelimesi aynı zamanda son
    // kelimesiyse ("node.js" değil, "!Meta" gibi) ek alabileceği için kelime başı olarak aranır.
    final anchorIsLast = anchor == stems.first;
    final present = anchorIsLast ? _prefixPresent(doc.tokens[field], anchor) : doc.hasToken(field, anchor);
    if (!present) return false;
    return caseSensitive ? _caseHit(re, doc.original[field]) : _regexHit(re, doc.normalized[field]);
  }

  /// Tek kelimelik terim: o kelimeyle başlayan ve geri kalanı Türkçe ek olan bir kelime var mı?
  bool _tokenHit(List<String> tokens) {
    for (final stem in stems) {
      final soft = stem != stems.first;
      for (var i = _lowerBound(tokens, stem); i < tokens.length && tokens[i].startsWith(stem); i++) {
        if (_validRest(stem, tokens[i].substring(stem.length), soft: soft)) return true;
      }
    }
    return false;
  }

  bool _validRest(String stem, String rest, {required bool soft}) {
    if (rest.isEmpty) return !soft;
    if (!turkish) return false;
    // Yumuşamış gövdeden sonra ünlüyle başlayan ek gelir ("robotig-i").
    if (soft && !_vowels.contains(rest[0])) return false;
    return turkishSuffix(rest, vowelEnd: _vowels.contains(stem[stem.length - 1]));
  }

  static bool _prefixPresent(List<String> tokens, String prefix) {
    final i = _lowerBound(tokens, prefix);
    return i < tokens.length && tokens[i].startsWith(prefix);
  }

  bool _regexHit(RegExp re, String normalized) {
    for (final m in re.allMatches(normalized)) {
      // Kelime başı: eşleşmenin önündeki karakter harf ya da rakam olmamalı.
      if (_wordAt(normalized, m.start - 1)) continue;
      final found = m.group(1)!;
      final rest = m.group(2)!;
      if (rest.startsWith("'") || rest.startsWith('’')) return true;
      if (_validRest(found, rest, soft: found != stems.first)) return true;
    }
    return false;
  }

  static bool _caseHit(RegExp re, String original) {
    for (final m in re.allMatches(original)) {
      if (_wordAt(original, m.start - 1) || _wordAt(original, m.end)) continue;
      return true;
    }
    return false;
  }
}

const _vowels = {'a', 'e', 'i', 'o', 'u'};

final RegExp _wordChar = RegExp(r'[\p{L}\p{N}]', unicode: true);

/// [index] konumundaki karakter harf ya da rakam mı? (Metnin dışı: hayır.)
bool _wordAt(String text, int index) {
  if (index < 0 || index >= text.length) return false;
  final unit = text.codeUnitAt(index);
  if (unit < 128) {
    return (unit >= 0x30 && unit <= 0x39) || (unit >= 0x41 && unit <= 0x5A) || (unit >= 0x61 && unit <= 0x7A);
  }
  // Vekil çiftler (emoji dışında nadir) ve diğer Unicode harfleri.
  if (unit >= 0xD800 && unit <= 0xDFFF) return true;
  return _wordChar.hasMatch(text[index]);
}

const _derivational = ['li', 'lu', 'siz', 'suz'];
const _plural = ['lar', 'ler'];
const _caseAfterPossessive = [
  'nin',
  'nun',
  'na',
  'ne',
  'nda',
  'nde',
  'ndan',
  'nden',
  'ni',
  'nu',
  'yla',
  'yle',
  'nca',
  'nce',
];
const _caseAfterVowel = [
  'nin', 'nun', 'ya', 'ye', 'yi', 'yu', 'da', 'de', 'ta', 'te', 'dan', 'den', 'tan', 'ten', 'yla', 'yle', 'la', 'le', //
  'ca', 'ce',
];
const _caseAfterConsonant = [
  'in',
  'un',
  'a',
  'e',
  'i',
  'u',
  'da',
  'de',
  'ta',
  'te',
  'dan',
  'den',
  'tan',
  'ten',
  'la',
  'le',
  'ca',
  'ce',
];
const _tail = ['', 'ki', 'dir', 'dur', 'tir', 'tur'];

/// Sadeleştirilmiş (küçük harf, Türkçe harfler Latin) bir kelime sonu Türkçe isim ekleri dizisi mi? Sıra: yapım eki
/// (-lı, -sız), çoğul (-lar), iyelik (-ı / -sı), hâl eki (-ın, -a, -da, -dan, -la …), -ki ya da -dır. Ünlü uyumu
/// gözetilmez (sadeleştirmede ı/i ve u/ü birleşir); amaç, kelimenin başka bir kelimenin başı olmadığını anlamak.
bool turkishSuffix(String rest, {required bool vowelEnd}) {
  if (rest.isEmpty) return true;
  bool tail(String r) => _tail.contains(r);
  bool caseThenTail(String r, {required bool afterPossessive, required bool vowel}) {
    if (tail(r)) return true;
    final options = afterPossessive ? _caseAfterPossessive : (vowel ? _caseAfterVowel : _caseAfterConsonant);
    return options.any((o) => r.startsWith(o) && tail(r.substring(o.length)));
  }

  bool possessiveThenCase(String r, {required bool vowel}) {
    if (caseThenTail(r, afterPossessive: false, vowel: vowel)) return true;
    final options = vowel ? const ['si', 'su'] : const ['i', 'u'];
    return options.any(
      (o) => r.startsWith(o) && caseThenTail(r.substring(o.length), afterPossessive: true, vowel: true),
    );
  }

  bool pluralThenRest(String r, {required bool vowel}) {
    if (possessiveThenCase(r, vowel: vowel)) return true;
    return _plural.any((o) => r.startsWith(o) && possessiveThenCase(r.substring(o.length), vowel: false));
  }

  if (pluralThenRest(rest, vowel: vowelEnd)) return true;
  return _derivational.any(
    (o) => rest.startsWith(o) && pluralThenRest(rest.substring(o.length), vowel: _vowels.contains(o[o.length - 1])),
  );
}

/// Kendi alanlarının ayrı isolate'ta hesaplanmış haberleri (bkz. [matchTopics]). Hesaplanan listede olmayan haberler
/// (ör. "1 yıl" filtresinin kartları) yerinde eşleştirilir.
class CustomMatches {
  const CustomMatches(this.universe, this.ids);

  static const empty = CustomMatches(<String>{}, <String, Set<String>>{});

  /// Taranan haberlerin kimlikleri.
  final Set<String> universe;

  /// Alan kimliği → alana giren haberlerin kimlikleri.
  final Map<String, Set<String>> ids;

  bool matches(CustomArea area, NewsItem item) {
    final set = ids[area.id];
    if (set != null && universe.contains(item.id)) return set.contains(item.id);
    return TopicMatcher(area).matches(item);
  }

  /// Alana giren haberler (verilen sırayla).
  List<NewsItem> itemsOf(CustomArea area, Iterable<NewsItem> items) => [
    for (final n in items)
      if (matches(area, n)) n,
  ];
}

/// Kendi alanlarının haberleri: alan kimliği → haber kimlikleri. Haber sayısı büyükse hesap ayrı bir isolate'ta
/// yapılır; arayüz takılmaz.
Future<Map<String, Set<String>>> matchTopics(List<NewsItem> items, List<CustomArea> areas) async {
  if (items.isEmpty || areas.isEmpty) return {for (final a in areas) a.id: <String>{}};
  final ids = [for (final n in items) n.id];
  final parts = [for (final n in items) topicParts(n)];
  final specs = [for (final a in areas) a.toJson()];
  if (parts.length * specs.length <= 4000) return _matchParts(ids, parts, specs);
  return Isolate.run(() => _matchParts(ids, parts, specs));
}

/// Her alanın haber sayısı (alan kimliğine göre); "+ Kendi alanını ekle" penceresindeki öneriler için.
Future<Map<String, int>> countTopics(List<NewsItem> items, List<CustomArea> areas) async {
  final matched = await matchTopics(items, areas);
  return {for (final e in matched.entries) e.key: e.value.length};
}

Map<String, Set<String>> _matchParts(List<String> ids, List<List<String>> parts, List<Map<String, dynamic>> specs) {
  final docs = [for (final p in parts) TopicDoc.fromParts(p)];
  final out = <String, Set<String>>{};
  for (final spec in specs) {
    final area = CustomArea.fromJson(spec);
    if (area == null) continue;
    final matcher = TopicMatcher(area);
    out[area.id] = {
      for (var i = 0; i < docs.length; i++)
        if (matcher.matchDoc(docs[i])) ids[i],
    };
  }
  return out;
}
