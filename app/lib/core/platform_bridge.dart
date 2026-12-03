import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Paylaşım hedefleri: WhatsApp, Instagram (Direkt), SMS, Telegram ya da Android'in paylaşım penceresi.
enum ShareTarget { whatsapp, instagram, sms, telegram, system }

/// Android tarafıyla (MainActivity.kt) konuşan köprü: paylaşılan haber bağlantıları ve uygulamalara paylaşım.
abstract final class PlatformBridge {
  static const _channel = MethodChannel('techpulse/platform');

  /// Uygulamayı açan ya da uygulama açıkken gelen son haber bağlantısı.
  static final ValueNotifier<String?> link = ValueNotifier(null);

  static bool _started = false;

  /// Bağlantı dinlemeyi başlatır; uygulama bir bağlantıyla açıldıysa onu [link]'e yazar.
  static Future<void> start() async {
    if (_started) return;
    _started = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onLink' && call.arguments is String) link.value = call.arguments as String;
      return null;
    });
    try {
      final initial = await _channel.invokeMethod<String>('getInitialLink');
      if (initial != null && initial.isNotEmpty) link.value = initial;
    } on MissingPluginException {
      // Testlerde ve Android dışı platformlarda köprü yoktur.
    } catch (error) {
      debugPrint('Bağlantı okunamadı: $error');
    }
  }

  /// Metni seçilen uygulamayla paylaşır. Uygulama yüklü değilse ya da açılamazsa false döner.
  static Future<bool> share(ShareTarget target, String text) async {
    try {
      return await _channel.invokeMethod<bool>('share', {'target': target.name, 'text': text}) ?? false;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }

  /// `techpulse://h/<kimlik>` ya da `https://…/techpulse/h/<kimlik>` bağlantısındaki haber kimliği.
  static String? articleId(String? url) {
    if (url == null) return null;
    final match = RegExp(r'(?:^techpulse://h/|/h/)([0-9a-f]{12,40})(?:[/?#]|$)').firstMatch(url.trim());
    return match?.group(1);
  }
}
