import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/links.dart';
import '../data/data_source.dart';
import '../data/models.dart';
import 'providers.dart';

/// Kimliği bilinen bir haberi açar (bildirim, paylaşılan bağlantı, okuma geçmişi). Önce akışta, sonra kaydedilenlerde
/// ve okuma geçmişinde, bulunamazsa 30 günlük arşivde arar. Haber açıldıysa true döner.
Future<bool> openArticleById(WidgetRef ref, String id) async {
  final item =
      ref.read(articlesProvider).where((n) => n.id == id).firstOrNull ??
      ref.read(savedListProvider).where((e) => e.id == id).firstOrNull?.item ??
      ref.read(historyProvider).value?.where((e) => e.item.id == id).firstOrNull?.item ??
      await fetchArchivedArticle(ref.read(dataSourceProvider), id);
  if (item == null || !item.readable) return false;
  ref.read(navProvider.notifier).openDetail(item);
  return true;
}

/// Bir haber kartına dokunulunca: arşiv kartının metni o günün arşiv dosyasından okunur (ağ gerekir).
Future<void> openNewsCard(WidgetRef ref, NewsItem item) async {
  if (!item.isArchivedCard) {
    ref.read(navProvider.notifier).openDetail(item);
    return;
  }
  final toast = ref.read(toastProvider.notifier);
  if (await openArticleById(ref, item.id)) return;
  // 30 günden eski haberin metni arşivde yok: haber kaynağın sitesinde açılır.
  final uri = webUri(item.url);
  final old = ref.read(clockProvider)().difference(item.publishedAt) > const Duration(days: 30);
  if (old && uri != null && await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
  toast.show('Haber açılamadı. İnternet bağlantınızı kontrol edin.');
}

/// Akıştan düşmüş bir haberi arşivden (v1/archive) okur; bulunamazsa null.
Future<NewsItem?> fetchArchivedArticle(DataSource source, String id) async {
  try {
    final index = jsonDecode(await source.getText('archive/index.json'));
    final ids = index is Map<String, dynamic> ? index['ids'] : null;
    final day = ids is Map<String, dynamic> ? ids[id] : null;
    if (day is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(day)) return null;
    final shard = jsonDecode(await source.getText('archive/$day.json'));
    final items = shard is Map<String, dynamic> ? shard['items'] : null;
    if (items is! List) return null;
    for (final raw in items) {
      if (raw is Map<String, dynamic> && raw['id'] == id) return NewsItem.fromJson(raw);
    }
  } catch (_) {
    // Ağ yoksa ya da arşiv bozuksa haber açılamaz; çağıran kullanıcıya bildirir.
  }
  return null;
}
