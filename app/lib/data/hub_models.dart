import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/areas.dart';

/// Alan sayfalarının veri sekmeleri (veri hattının `v1/*.json` dosyaları). Bozuk kayıtlar atlanır; Türkçe metin
/// henüz yazılmamışsa özgün metin gösterilir.

String? _str(Object? v) => v is String && v.trim().isNotEmpty ? v.trim() : null;
int _int(Object? v) => v is num ? v.toInt() : 0;
double _double(Object? v) => v is num ? v.toDouble() : 0;
DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;
List<String> _strings(Object? v) => v is List ? v.whereType<String>().toList() : const [];

List<T> _items<T>(String body, T? Function(Map<String, dynamic>) parse) {
  final decoded = jsonDecode(body);
  if (decoded is! Map<String, dynamic>) throw const FormatException('Beklenmeyen veri biçimi');
  final items = decoded['items'];
  if (items is! List) throw const FormatException('Kayıt listesi yok');
  final out = <T>[];
  for (final raw in items) {
    if (raw is! Map<String, dynamic>) continue;
    try {
      final item = parse(raw);
      if (item != null) out.add(item);
    } catch (_) {
      // Tek bir bozuk kayıt listenin tamamını düşürmez.
    }
  }
  return out;
}

@immutable
class ModelInfo {
  const ModelInfo({
    required this.id,
    required this.name,
    required this.author,
    required this.url,
    required this.task,
    required this.likes,
    required this.downloads,
    required this.parameters,
    required this.license,
    required this.createdAt,
    required this.summary,
    required this.rank,
  });

  final String id;
  final String name;
  final String author;
  final String url;
  final String task;
  final int likes;
  final int downloads;
  final int? parameters;
  final String? license;
  final DateTime? createdAt;
  final String? summary;
  final int rank;

  static ModelInfo? fromJson(Map<String, dynamic> j) {
    final id = _str(j['id']);
    final url = _str(j['url']);
    if (id == null || url == null) return null;
    final params = j['parameters'];
    return ModelInfo(
      id: id,
      name: _str(j['name']) ?? id,
      author: _str(j['author']) ?? '',
      url: url,
      task: _str(j['task']) ?? '',
      likes: _int(j['likes']),
      downloads: _int(j['downloads']),
      parameters: params is num && params > 0 ? params.toInt() : null,
      license: _str(j['license']),
      createdAt: _date(j['createdAt']),
      summary: _str(j['summaryTr']),
      rank: _int(j['rank']),
    );
  }

  static List<ModelInfo> parse(String body) => _items(body, fromJson)..sort((a, b) => a.rank.compareTo(b.rank));
}

@immutable
class PaperInfo {
  const PaperInfo({
    required this.id,
    required this.url,
    required this.titleOriginal,
    required this.titleTr,
    required this.summaryTr,
    required this.abstractOriginal,
    required this.upvotes,
    required this.publishedAt,
  });

  final String id;
  final String url;
  final String titleOriginal;
  final String? titleTr;
  final String? summaryTr;
  final String abstractOriginal;
  final int upvotes;
  final DateTime publishedAt;

  String get title => titleTr ?? titleOriginal;

  static PaperInfo? fromJson(Map<String, dynamic> j) {
    final id = _str(j['id']);
    final title = _str(j['titleOriginal']);
    final date = _date(j['publishedAt']);
    if (id == null || title == null || date == null) return null;
    return PaperInfo(
      id: id,
      url: _str(j['url']) ?? _str(j['arxivUrl']) ?? 'https://huggingface.co/papers/$id',
      titleOriginal: title,
      titleTr: _str(j['titleTr']),
      summaryTr: _str(j['summaryTr']),
      abstractOriginal: _str(j['abstractOriginal']) ?? '',
      upvotes: _int(j['upvotes']),
      publishedAt: date,
    );
  }

  static List<PaperInfo> parse(String body) => _items(body, fromJson);
}

/// CISA'nın "aktif olarak sömürülen açıklar" listesi (KEV).
@immutable
class KevInfo {
  const KevInfo({
    required this.cveId,
    required this.vendor,
    required this.product,
    required this.name,
    required this.description,
    required this.dateAdded,
    required this.dueDate,
    required this.ransomware,
    required this.url,
  });

  final String cveId;
  final String vendor;
  final String product;
  final String name;
  final String description;
  final DateTime dateAdded;
  final DateTime? dueDate;
  final bool ransomware;
  final String url;

  static KevInfo? fromJson(Map<String, dynamic> j) {
    final cve = _str(j['cveId']);
    final added = _date(j['dateAdded']);
    if (cve == null || added == null) return null;
    return KevInfo(
      cveId: cve,
      vendor: _str(j['vendor']) ?? '',
      product: _str(j['product']) ?? '',
      name: _str(j['nameTr']) ?? _str(j['nameOriginal']) ?? cve,
      description: _str(j['descriptionTr']) ?? _str(j['descriptionOriginal']) ?? '',
      dateAdded: added,
      dueDate: _date(j['dueDate']),
      ransomware: j['ransomware'] == true,
      url: _str(j['nvdUrl']) ?? 'https://nvd.nist.gov/vuln/detail/$cve',
    );
  }

  static List<KevInfo> parse(String body) => _items(body, fromJson)..sort((a, b) => b.dateAdded.compareTo(a.dateAdded));
}

/// CVSS v3 seviyesi: puan aralıklarıyla (kritik 9-10, yüksek 7-8.9, orta 4-6.9, düşük 0.1-3.9).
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

/// NVD'de son günlerde yayımlanan güvenlik açıkları (kritik, yüksek ve orta seviye).
@immutable
class CveInfo {
  const CveInfo({
    required this.id,
    required this.publishedAt,
    required this.score,
    required this.title,
    required this.summary,
    required this.url,
    required this.kev,
    required this.cwes,
  });

  final String id;
  final DateTime publishedAt;
  final double score;
  final String? title;
  final String summary;
  final String url;
  final bool kev;
  final List<String> cwes;

  CvssSeverity get severity => CvssSeverity.of(score);

  static CveInfo? fromJson(Map<String, dynamic> j) {
    final id = _str(j['id']);
    final date = _date(j['publishedAt']);
    if (id == null || date == null) return null;
    return CveInfo(
      id: id,
      publishedAt: date,
      score: _double(j['score']),
      title: _str(j['titleTr']),
      summary: _str(j['summaryTr']) ?? _str(j['descriptionOriginal']) ?? '',
      url: _str(j['url']) ?? 'https://nvd.nist.gov/vuln/detail/$id',
      kev: j['kev'] == true,
      cwes: _strings(j['cwes']),
    );
  }

  static List<CveInfo> parse(String body) => _items(body, fromJson);
}

@immutable
class ReleaseInfo {
  const ReleaseInfo({
    required this.id,
    required this.name,
    required this.area,
    required this.subtopic,
    required this.desc,
    required this.version,
    required this.title,
    required this.publishedAt,
    required this.url,
  });

  final String id;
  final String name;
  final Area area;
  final String subtopic;
  final String desc;
  final String version;
  final String? title;
  final DateTime publishedAt;
  final String url;

  static ReleaseInfo? fromJson(Map<String, dynamic> j) {
    final id = _str(j['id']);
    final area = Area.fromId(j['area']);
    final version = _str(j['version']);
    final date = _date(j['publishedAt']);
    final url = _str(j['url']);
    if (id == null || area == null || version == null || date == null || url == null) return null;
    return ReleaseInfo(
      id: id,
      name: _str(j['name']) ?? id,
      area: area,
      subtopic: _str(j['subtopic']) ?? '',
      desc: _str(j['desc']) ?? '',
      version: version,
      title: _str(j['title']),
      publishedAt: date,
      url: url,
    );
  }

  static List<ReleaseInfo> parse(String body) =>
      _items(body, fromJson)..sort((a, b) => b.publishedAt.compareTo(a.publishedAt));
}

@immutable
class DatasetInfo {
  const DatasetInfo({
    required this.id,
    required this.name,
    required this.author,
    required this.url,
    required this.likes,
    required this.downloads,
    required this.tasks,
    required this.size,
    required this.license,
    required this.summary,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String author;
  final String url;
  final int likes;
  final int downloads;
  final List<String> tasks;
  final String? size;
  final String? license;
  final String? summary;
  final DateTime? updatedAt;

  static DatasetInfo? fromJson(Map<String, dynamic> j) {
    final id = _str(j['id']);
    final url = _str(j['url']);
    if (id == null || url == null) return null;
    return DatasetInfo(
      id: id,
      name: _str(j['name']) ?? id,
      author: _str(j['author']) ?? '',
      url: url,
      likes: _int(j['likes']),
      downloads: _int(j['downloads']),
      tasks: _strings(j['tasks']),
      size: _str(j['size']),
      license: _str(j['license']),
      summary: _str(j['summaryTr']) ?? _str(j['descriptionOriginal']),
      updatedAt: _date(j['updatedAt']),
    );
  }

  static List<DatasetInfo> parse(String body) => _items(body, fromJson);
}

enum IncidentStatus { resolved, ongoing, maintenance }

@immutable
class IncidentInfo {
  const IncidentInfo({
    required this.id,
    required this.provider,
    required this.title,
    required this.status,
    required this.startedAt,
    required this.url,
  });

  final String id;
  final String provider;
  final String title;
  final IncidentStatus status;
  final DateTime startedAt;
  final String url;

  static IncidentInfo? fromJson(Map<String, dynamic> j) {
    final id = _str(j['id']);
    final date = _date(j['startedAt']);
    final title = _str(j['titleTr']) ?? _str(j['title']);
    if (id == null || date == null || title == null) return null;
    return IncidentInfo(
      id: id,
      provider: _str(j['provider']) ?? '',
      title: title,
      status: IncidentStatus.values.where((s) => s.name == j['status']).firstOrNull ?? IncidentStatus.ongoing,
      startedAt: date,
      url: _str(j['url']) ?? '',
    );
  }

  static List<IncidentInfo> parse(String body) => _items(body, fromJson);
}

enum GameList { topSeller, mostPlayed }

/// Steam'de çok satan ve en çok oynanan oyunlar (Oyun Geliştirme → Popüler Oyunlar).
@immutable
class GameInfo {
  const GameInfo({
    required this.id,
    required this.name,
    required this.url,
    required this.imageUrl,
    required this.list,
    required this.rank,
    required this.peakPlayers,
    required this.genres,
    required this.developers,
    required this.releasedAt,
    required this.free,
    required this.summary,
  });

  final String id;
  final String name;
  final String url;
  final String? imageUrl;
  final GameList list;
  final int rank;
  final int? peakPlayers;
  final List<String> genres;
  final List<String> developers;
  final DateTime? releasedAt;
  final bool free;
  final String summary;

  /// Son 60 günde çıktıysa "Yeni".
  bool isNew(DateTime now) => releasedAt != null && now.difference(releasedAt!).inDays <= 60;

  static GameInfo? fromJson(Map<String, dynamic> j) {
    final id = _str(j['id']);
    final name = _str(j['name']);
    final url = _str(j['url']);
    final list = switch (j['list']) {
      'topseller' => GameList.topSeller,
      'mostplayed' => GameList.mostPlayed,
      _ => null,
    };
    if (id == null || name == null || url == null || list == null) return null;
    final peak = j['peakPlayers'];
    return GameInfo(
      id: id,
      name: name,
      url: url,
      imageUrl: _str(j['imageUrl']),
      list: list,
      rank: _int(j['rank']),
      peakPlayers: peak is num && peak > 0 ? peak.toInt() : null,
      genres: _strings(j['genres']),
      developers: _strings(j['developers']),
      releasedAt: _date(j['releasedAt']),
      free: j['free'] == true,
      summary: _str(j['summaryTr']) ?? _str(j['descriptionOriginal']) ?? '',
    );
  }

  static List<GameInfo> parse(String body) => _items(body, fromJson)..sort((a, b) => a.rank.compareTo(b.rank));
}
