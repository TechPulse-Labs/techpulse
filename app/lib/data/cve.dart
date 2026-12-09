import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/format.dart';

/// Güvenlik açığı bülteni (cves.json): NVD'de son günlerde yayımlanan CVSS 4.0 ve üstü açıklar. Etkilenen ürün,
/// sürümler ve yama bilgisi CVE.org kaydından; Türkçe bülten metni (giriş, önerilen önlemler) veri hattında kurulur,
/// haber kartı olan uyarılarda yapay zeka editörünün yazdığı metin kullanılır.

/// CVSS v3 seviyesi.
enum CvssSeverity {
  critical('Kritik'),
  high('Yüksek'),
  medium('Orta'),
  low('Düşük');

  const CvssSeverity(this.label);

  final String label;

  static CvssSeverity of(double score) => score >= 9
      ? critical
      : score >= 7
      ? high
      : score >= 4
      ? medium
      : low;
}

String? _text(Object? value) => value is String && value.trim().isNotEmpty ? value.trim() : null;

/// Türkçe metin ([plainTr] uygulanmış); adres, kimlik ve özgün İngilizce metin için [_text] kullanılır.
String? _trText(Object? value) => plainTrOrNull(_text(value));

List<String> _trTexts(Object? value) => _texts(value).map(plainTr).toList();

List<String> _texts(Object? value) =>
    value is List<dynamic> ? value.whereType<String>().map((s) => s.trim()).where((s) => s.isNotEmpty).toList() : const [];

@immutable
class CveInfo {
  const CveInfo({
    required this.id,
    required this.publishedAt,
    required this.score,
    required this.vector,
    required this.cwes,
    required this.vendor,
    required this.product,
    required this.description,
    required this.descriptionTr,
    required this.url,
    required this.kev,
    required this.kevDueDate,
    required this.ransomware,
    required this.versions,
    required this.fixedVersion,
    required this.advisoryUrl,
    required this.patch,
    required this.enriched,
    required this.name,
    required this.intro,
    required this.actions,
    required this.attackPath,
    required this.weakness,
  });

  final String id;
  final DateTime publishedAt;
  final double score;
  final String? vector;
  final List<String> cwes;
  final String? vendor;
  final String? product;

  /// Kayıttaki özgün açıklama (İngilizce).
  final String description;

  /// Açıklamanın Türkçesi (yapay zeka çevirir; henüz çevrilmediyse null).
  final String? descriptionTr;

  /// NVD kaydı.
  final String url;

  /// CISA'nın aktif istismar edilen açıklar kataloğunda (KEV) mı?
  final bool kev;
  final DateTime? kevDueDate;
  final bool ransomware;
  final List<String> versions;
  final String? fixedVersion;

  /// Üreticinin güvenlik duyurusu.
  final String? advisoryUrl;

  /// Üretici düzeltme ya da duyuru yayımladı mı?
  final bool patch;

  /// Etkilenen ürün ve yama bilgisi CVE.org kaydından okundu mu? (Okunmadıysa yama durumu doğrulanmamıştır.)
  final bool enriched;

  /// Açık Adı (Türkçe).
  final String name;

  /// Giriş paragrafı.
  final String intro;
  final List<String> actions;
  final String? attackPath;
  final String? weakness;

  CvssSeverity get severity => CvssSeverity.of(score);

  /// "Microsoft" + "Microsoft Exchange Server" → "Microsoft Exchange Server".
  String get technology {
    final v = vendor;
    final p = product;
    // CVE.org kaydı henüz okunmadıysa ürün bilinmiyor değil, bekleniyor.
    if (p == null) return v ?? (enriched ? 'Belirtilmemiş' : 'Ürün bilgisi bekleniyor');
    if (v == null) return p;
    String first(String s) => s.split(RegExp(r'\s+')).first.toLowerCase();
    return first(p) == first(v) ? p : '$v $p';
  }

  /// "Kritik (CVSS 9.8/10)".
  String get riskLabel => '${severity.label} (CVSS ${score.toStringAsFixed(1)}/10)';

  String get patchLabel {
    if (fixedVersion != null) return 'Yayımlandı (düzeltilmiş sürüm: $fixedVersion)';
    if (patch) return 'Yayımlandı';
    if (enriched) return 'Henüz yayımlanmadı';
    return 'Doğrulanmadı (üreticinin duyurusunu kontrol edin)';
  }

  /// Bülten başlığı: "Kritik Güvenlik Uyarısı", KEV'deyse "Aktif İstismar Uyarısı".
  String get headline => kev ? 'Aktif İstismar Uyarısı' : '${severity.label} Güvenlik Uyarısı';

  static CveInfo? fromJson(Map<String, dynamic> j) {
    final id = _text(j['id']);
    final date = j['publishedAt'] is String ? DateTime.tryParse(j['publishedAt'] as String)?.toLocal() : null;
    final score = j['score'] is num ? (j['score'] as num).toDouble() : null;
    if (id == null || date == null || score == null) return null;
    final bulletin = j['bulletin'] is Map<String, dynamic> ? j['bulletin'] as Map<String, dynamic> : const <String, dynamic>{};
    final description = _text(j['descriptionOriginal']) ?? '';
    final aiActions = _trTexts(j['actionsTr']);
    final url = _text(j['url']);
    final advisory = _text(j['advisoryUrl']);
    return CveInfo(
      id: id,
      publishedAt: date,
      score: score,
      vector: _text(j['vector']),
      cwes: _texts(j['cwes']),
      vendor: _text(j['vendor']),
      product: _text(j['product']),
      description: description,
      descriptionTr: _trText(j['descriptionTr']),
      url: url != null && url.startsWith('https://') ? url : 'https://nvd.nist.gov/vuln/detail/$id',
      kev: j['kev'] == true,
      kevDueDate: j['kevDueDate'] is String ? DateTime.tryParse(j['kevDueDate'] as String) : null,
      ransomware: j['ransomware'] == true,
      versions: _texts(j['versions']),
      fixedVersion: _text(j['fixedVersion']),
      advisoryUrl: advisory != null && advisory.startsWith('https://') ? advisory : null,
      patch: j['patch'] == true,
      enriched: j['enriched'] == true,
      // Yapay zekanın yazdığı metin (haber kartı olan uyarılar) önce gelir; yoksa veri hattının kalıp metni.
      name: _trText(j['titleTr']) ?? _trText(bulletin['name']) ?? id,
      intro: _trText(j['summaryTr']) ?? _trText(bulletin['intro']) ?? description,
      actions: aiActions.isNotEmpty ? aiActions : _trTexts(bulletin['actions']),
      attackPath: _trText(bulletin['attackPath']),
      weakness: _trText(bulletin['weakness']) ?? _text(_texts(j['cwes']).join(', ')),
    );
  }

  /// cves.json; biçimi bozuk kayıtlar atlanır.
  static List<CveInfo> parse(String body) {
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic> || decoded['items'] is! List<dynamic>) {
      throw const FormatException('cves.json beklenen biçimde değil');
    }
    return (decoded['items'] as List<dynamic>).whereType<Map<String, dynamic>>().map(CveInfo.fromJson).whereType<CveInfo>().toList();
  }

  /// Bu boyutun (karakter) altındaki gövde arayüz isolate'inde ayrıştırılır: isolate başlatmanın maliyeti küçük
  /// dosyada kazançtan büyüktür; test verileri de böylece eşzamanlı kalır (flutter_test'in sahte zamanında gerçek
  /// isolate'in sonucu beklenemez).
  static const backgroundThreshold = 200 * 1024;

  /// [parse]'ın arayüzü dondurmayan sürümü: cves.json (~3 MB, ~1800 kayıt) ayrı isolate'te ayrıştırılır.
  /// Sonuç ve hatalar (ör. FormatException) [parse] ile aynıdır.
  static Future<List<CveInfo>> parseInBackground(String body) async {
    if (body.length < backgroundThreshold) return parse(body);
    return compute(parse, body, debugLabel: 'cves.json');
  }
}

/// Bülten listesi: seçilen eşiğin üstündeki açıklar; aktif istismar edilenler (KEV) en üstte, sonra en yeniler.
List<CveInfo> cveBulletinList(List<CveInfo> all, int minScore) {
  final items = all.where((c) => c.score >= minScore).toList()
    ..sort((a, b) {
      if (a.kev != b.kev) return a.kev ? -1 : 1;
      final byDate = b.publishedAt.compareTo(a.publishedAt);
      return byDate != 0 ? byDate : b.score.compareTo(a.score);
    });
  return items;
}
