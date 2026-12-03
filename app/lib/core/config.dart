import 'package:flutter/widgets.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Uygulamanın derleme zamanı ayarları.
///
/// Veri adresi koda gömülü değildir; derlerken şöyle verilir:
/// `flutter run --dart-define=API_BASE_URL=https://kullanici.github.io/techpulse/v1/`
/// Verilmezse aşağıdaki varsayılan adres kullanılır.
abstract final class AppConfig {
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://esmanuryildizhan.github.io/techpulse/v1/',
  );

  /// Ağ cevabı bu süreden yeniyse uygulama açılışında tekrar indirilmez.
  static const Duration cacheFreshness = Duration(minutes: 2);

  /// Haber görselleri ağdan yüklensin mi? Testler bunu kapatır.
  static bool networkImages = true;

  /// Testlerde görsel adresini yerel bir dosyaya çevirir (ekran görüntüleri gerçek görsellerle çıksın).
  static ImageProvider? Function(String url)? imageOverride;

  static const String appName = 'TechPulse';

  /// Paylaşılan haber sayfalarının kökü (veri adresinin bir üstü): `<site>/h/<kimlik>`.
  static String get siteUrl => apiBaseUrl.replaceFirst(RegExp(r'/v1/?$'), '').replaceFirst(RegExp(r'/+$'), '');

  /// Bir haberin paylaşım bağlantısı.
  static String shareLink(String id) => '$siteUrl/h/$id';

  /// Uygulamanın Android kurulum dosyası (GitHub sürümü).
  static const String apkUrl = 'https://github.com/esmanuryildizhan/techpulse/releases/latest/download/TechPulse.apk';

  /// Açılış ekranının en kısa süresi (logo görünür kalsın).
  static Duration splashMinimum = const Duration(milliseconds: 1400);

  /// Uygulama sürümü: kurulu paketten okunur (pubspec.yaml → version).
  static String appVersion = '5.0.0';

  static Future<void> loadVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (info.version.isNotEmpty) appVersion = info.version;
    } catch (_) {
      // Sürüm okunamazsa derlemedeki varsayılan kalır.
    }
  }
}
