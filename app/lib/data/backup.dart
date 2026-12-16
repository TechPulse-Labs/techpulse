import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../core/areas.dart';
import '../core/format.dart';
import '../state/custom_areas.dart';
import '../state/providers.dart';
import 'models.dart';

/// Kaydedilenlerin yedeği: JSON (yeni telefona aktarım) ve PDF (okunabilir not arşivi).

/// Dosya kaydetme ve seçme (testlerde sahtesi verilir).
abstract interface class BackupIo {
  /// Dosyayı kullanıcının seçtiği yere kaydeder; vazgeçilirse false.
  Future<bool> save(String fileName, Uint8List bytes, String mimeType);

  /// JSON yedek dosyası seçtirir; vazgeçilirse null.
  Future<Uint8List?> pickJson();
}

class FilePickerBackupIo implements BackupIo {
  const FilePickerBackupIo();

  @override
  Future<bool> save(String fileName, Uint8List bytes, String mimeType) async {
    final uri = await FilePicker.saveFile(fileName: fileName, bytes: bytes, mimeType: mimeType);
    return uri != null;
  }

  @override
  Future<Uint8List?> pickJson() async {
    final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: const ['json']);
    return file?.readAsBytes();
  }
}

String backupFileName(DateTime now) => 'techpulse-yedek-${Fmt.isoDay(now)}.json';
String pdfFileName(DateTime now) => 'techpulse-notlar-${Fmt.isoDay(now)}.pdf';

/// `{app, version, exportedAt, interests, customAreas, savedItems}`; her kayıtta haberin tamamı da bulunur.
String buildBackupJson({
  required List<Area> interests,
  required List<SavedEntry> entries,
  required DateTime now,
  required String version,
  List<CustomArea> customAreas = const [],
}) {
  final payload = {
    'app': 'TechPulse',
    'version': version,
    'exportedAt': now.toUtc().toIso8601String(),
    'interests': interests.map((a) => a.label).toList(),
    if (customAreas.isNotEmpty) 'customAreas': [for (final a in customAreas) a.toJson()],
    'savedItems': [
      for (var i = 0; i < entries.length; i++)
        {
          'id': i + 1,
          'articleId': entries[i].id,
          'topic': entries[i].item.area?.label ?? '',
          'savedAt': Fmt.savedAgo(entries[i].savedAt, now: now),
          'savedAtIso': entries[i].savedAt.toUtc().toIso8601String(),
          'hoursAgo': now.difference(entries[i].savedAt).inHours,
          'title': entries[i].item.title,
          'note': entries[i].note,
          'paraComments': entries[i].paraComments,
          'article': entries[i].item.toJson(),
        },
    ],
  };
  return const JsonEncoder.withIndent('  ').convert(payload);
}

class RestoredBackup {
  const RestoredBackup({required this.entries, required this.interests, this.customAreas});

  final List<SavedEntry> entries;

  /// Yedekte alan seçimi yoksa null.
  final List<Area>? interests;

  /// Yedekte kendi alanları yoksa null (eski yedekler).
  final List<CustomArea>? customAreas;
}

/// Yedeği okur. TechPulse yedeği değilse [FormatException] fırlatır.
RestoredBackup parseBackup(String body, DateTime now) {
  final decoded = jsonDecode(body);
  if (decoded is! Map<String, dynamic> || decoded['savedItems'] is! List<dynamic>) {
    throw const FormatException('TechPulse yedeği değil');
  }
  final entries = <SavedEntry>[];
  for (final raw in decoded['savedItems'] as List<dynamic>) {
    if (raw is! Map<String, dynamic>) continue;
    final article = raw['article'];
    final area = Area.fromLabel(raw['topic']) ?? Area.fromId(raw['topic']);
    NewsItem item;
    try {
      item = article is Map<String, dynamic>
          ? NewsItem.fromJson(article)
          : NewsItem.minimal(id: '${raw['articleId'] ?? raw['id']}', title: '${raw['title'] ?? ''}', area: area);
    } catch (_) {
      continue;
    }
    final iso = raw['savedAtIso'];
    final hours = raw['hoursAgo'];
    final savedAt =
        (iso is String ? DateTime.tryParse(iso)?.toLocal() : null) ??
        now.subtract(Duration(hours: hours is num ? hours.toInt() : 0));
    final comments = <String, String>{};
    final rawComments = raw['paraComments'];
    if (rawComments is Map<String, dynamic>) {
      for (final e in rawComments.entries) {
        if (e.value is! String || (e.value as String).trim().isEmpty) continue;
        // Prototip biçimi ("0": not) Temel anlatımın paragrafı sayılır.
        final key = SavedEntry.parseParaKey(e.key) != null
            ? e.key
            : (int.tryParse(e.key) != null ? 'simple:${e.key}' : null);
        if (key != null) comments[key] = e.value as String;
      }
    }
    entries.add(
      SavedEntry(
        item: item,
        savedAt: savedAt,
        note: raw['note'] is String ? raw['note'] as String : '',
        paraComments: comments,
      ),
    );
  }
  final rawInterests = decoded['interests'];
  List<Area>? interests;
  if (rawInterests is List<dynamic> && rawInterests.isNotEmpty) {
    interests = rawInterests.map((v) => Area.fromLabel(v) ?? Area.fromId(v)).whereType<Area>().toList();
    if (interests.isEmpty) interests = null;
  }
  final rawCustom = decoded['customAreas'];
  final customAreas = rawCustom is List<dynamic> ? [for (final raw in rawCustom) ?CustomArea.fromJson(raw)] : null;
  return RestoredBackup(entries: entries, interests: interests, customAreas: customAreas);
}

/// Kaydedilenler ve çalışma notları: A4, prototipteki düzen ve renklerle; Türkçe harfler korunur.
Future<Uint8List> buildNotesPdf(List<SavedEntry> entries, DateTime now) async {
  Future<pw.Font> font(String name) async => pw.Font.ttf(await rootBundle.load('assets/fonts/$name'));
  final regular = await font('Inter-Regular.ttf');
  final bold = await font('Inter-Bold.ttf');
  final italic = await font('Inter-Italic.ttf');
  final monoBold = await font('JetBrainsMono-Bold.ttf');

  const navy = PdfColor.fromInt(0xFF121833);
  const muted = PdfColor.fromInt(0xFF5C5452);
  const plum = PdfColor.fromInt(0xFF510F3D);
  const noteText = PdfColor.fromInt(0xFF2A081F);
  const paraText = PdfColor.fromInt(0xFF4B4146);
  const noteFill = PdfColor.fromInt(0xFFF5EFEA);
  const rule = PdfColor.fromInt(0xFFE7DDD6);

  final doc = pw.Document(title: 'TechPulse - Kaydedilenler ve Çalışma Notları', author: 'TechPulse');
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(44, 38, 44, 48),
      theme: pw.ThemeData.withFont(base: regular, bold: bold, italic: italic),
      build: (context) => [
        pw.Text(
          'TechPulse - Kaydedilenler ve Çalışma Notları',
          style: pw.TextStyle(font: bold, fontSize: 17, color: navy),
        ),
        pw.SizedBox(height: 6),
        pw.Text(
          'Tarih: ${Fmt.longDate(now)}  |  Toplam Kayıt: ${entries.length}',
          style: pw.TextStyle(font: regular, fontSize: 10, color: muted),
        ),
        pw.SizedBox(height: 6),
        pw.Container(height: 1.2, color: navy),
        pw.SizedBox(height: 18),
        if (entries.isEmpty)
          pw.Text(
            'Henüz kaydedilmiş makale veya çalışma notu bulunmuyor.',
            style: pw.TextStyle(font: regular, fontSize: 11, color: muted),
          )
        else
          for (var i = 0; i < entries.length; i++)
            ..._pdfEntry(i, entries[i], now, regular, bold, italic, monoBold, (
              navy: navy,
              plum: plum,
              noteText: noteText,
              paraText: paraText,
              noteFill: noteFill,
              rule: rule,
            )),
      ],
    ),
  );
  return doc.save();
}

typedef _PdfColors = ({
  PdfColor navy,
  PdfColor plum,
  PdfColor noteText,
  PdfColor paraText,
  PdfColor noteFill,
  PdfColor rule,
});

List<pw.Widget> _pdfEntry(
  int index,
  SavedEntry e,
  DateTime now,
  pw.Font regular,
  pw.Font bold,
  pw.Font italic,
  pw.Font monoBold,
  _PdfColors c,
) {
  final topic = Fmt.upper(e.item.area?.label ?? 'TECHPULSE');
  final comments = e.paraComments.entries.toList()
    ..sort((a, b) {
      final pa = SavedEntry.parseParaKey(a.key);
      final pb = SavedEntry.parseParaKey(b.key);
      if (pa == null || pb == null) return a.key.compareTo(b.key);
      final byMode = pa.$1.index.compareTo(pb.$1.index);
      return byMode != 0 ? byMode : pa.$2.compareTo(pb.$2);
    });
  return [
    pw.Text(
      '#${index + 1}  |  $topic  |  ${Fmt.savedAgo(e.savedAt, now: now)}',
      style: pw.TextStyle(font: monoBold, fontSize: 9, color: c.plum),
    ),
    pw.SizedBox(height: 5),
    pw.Text(
      e.item.title,
      style: pw.TextStyle(font: bold, fontSize: 12, color: c.navy, lineSpacing: 2),
    ),
    pw.SizedBox(height: 8),
    if (e.note.isNotEmpty) ...[
      pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: pw.BoxDecoration(color: c.noteFill, borderRadius: pw.BorderRadius.circular(4)),
        child: pw.Text(
          'Kişisel Not: ${e.note}',
          style: pw.TextStyle(font: regular, fontSize: 10, color: c.noteText, lineSpacing: 2),
        ),
      ),
      pw.SizedBox(height: 8),
    ],
    for (final comment in comments) ...[
      pw.Container(
        margin: const pw.EdgeInsets.only(left: 6),
        padding: const pw.EdgeInsets.only(left: 8),
        decoration: pw.BoxDecoration(
          border: pw.Border(left: pw.BorderSide(color: c.plum, width: 2)),
        ),
        child: pw.Text(
          '${_paraLabel(comment.key)}: ${comment.value}',
          style: pw.TextStyle(font: italic, fontSize: 9.5, color: c.paraText, lineSpacing: 2),
        ),
      ),
      pw.SizedBox(height: 6),
    ],
    pw.Container(height: 0.6, color: c.rule),
    pw.SizedBox(height: 14),
  ];
}

String _paraLabel(String key) {
  final parsed = SavedEntry.parseParaKey(key);
  if (parsed == null) return 'Paragraf Notu';
  final (mode, index) = parsed;
  return '${index + 1}. Paragraf Notu (${mode == ReadingMode.technical ? 'Teknik' : 'Temel'})';
}
