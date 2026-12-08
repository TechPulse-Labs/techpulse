import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'config.dart';

/// "Yeni sürüm var" denetimi.
///
/// Uygulama Play Store'da olmadığı için güncellemeler kendiliğinden gelmez. Açılışta (en fazla 6 saatte bir) GitHub'daki
/// "latest" sürümünün notlarındaki derleme numarasına bakılır; kurulu derlemeden yeniyse kullanıcıya haber verilir.
/// Bu denetim yalnızca GitHub'dan herkese açık sürüm bilgisini okur, hiçbir bilgi göndermez.
abstract final class UpdateCheck {
  static const lastCheckKey = 'techpulse_update_last_check';
  static const dismissedKey = 'techpulse_update_dismissed_build';
  static const interval = Duration(hours: 6);

  /// Sürüm notlarındaki "Derleme 45" ifadesinden derleme numarası.
  static int? buildFromNotes(String? notes) {
    if (notes == null) return null;
    final match = RegExp(r'Derleme\s+(\d+)').firstMatch(notes);
    return match == null ? null : int.tryParse(match.group(1)!);
  }

  /// Kullanıcıya gösterilecek yeni derleme numarası; gösterilecek bir şey yoksa null.
  static int? newerBuild({required int installed, required int? latest, int? dismissed}) {
    if (installed <= 0 || latest == null || latest <= installed) return null;
    if (dismissed != null && latest <= dismissed) return null;
    return latest;
  }

  /// GitHub'a sorar. Ağ yoksa, sınır aşılmışsa ya da yerel/test derlemesiyse (derleme numarası 0) null döner.
  static Future<int?> check(SharedPreferences prefs, {Dio? dio, DateTime? now}) async {
    const installed = AppConfig.buildNumber;
    if (installed <= 0) return null;
    final time = now ?? DateTime.now();
    final last = prefs.getInt(lastCheckKey);
    if (last != null && time.difference(DateTime.fromMillisecondsSinceEpoch(last)) < interval) return null;
    try {
      final client = dio ??
          Dio(BaseOptions(
            connectTimeout: const Duration(seconds: 8),
            receiveTimeout: const Duration(seconds: 8),
            headers: const {'Accept': 'application/vnd.github+json'},
          ));
      final response = await client.get<Map<String, dynamic>>(
        'https://api.github.com/repos/${AppConfig.repository}/releases/tags/latest',
      );
      await prefs.setInt(lastCheckKey, time.millisecondsSinceEpoch);
      return newerBuild(
        installed: installed,
        latest: buildFromNotes(response.data?['body'] as String?),
        dismissed: prefs.getInt(dismissedKey),
      );
    } catch (_) {
      return null;
    }
  }

  /// "Sonra" denince bu derleme için bir daha sorulmaz (daha yenisi çıkınca yine sorulur).
  static Future<void> dismiss(SharedPreferences prefs, int build) => prefs.setInt(dismissedKey, build);

  static String get releasePage => 'https://github.com/${AppConfig.repository}/releases/latest';
}
