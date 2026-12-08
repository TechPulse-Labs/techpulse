/// Dışarıda (tarayıcıda) açılacak bağlantılar yalnızca http ve https olabilir.
///
/// Haber adresleri veri hattından ya da kullanıcının içe aktardığı yedek dosyasından gelir. `intent:`, `file:`,
/// `content:` ya da başka bir uygulamanın şeması gibi adresler hiçbir zaman açılmaz.
Uri? webUri(String? url) {
  if (url == null) return null;
  final uri = Uri.tryParse(url.trim());
  if (uri == null || uri.host.isEmpty) return null;
  final scheme = uri.scheme.toLowerCase();
  return scheme == 'https' || scheme == 'http' ? uri : null;
}
