import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/areas.dart';
import '../data/models.dart';

/// Bir alanın hangi haberlerinin bildirim olarak geleceği.
enum NotifyLevel {
  /// Alandaki her yeni haber ve yazı.
  all('Tümü'),

  /// Yalnızca önemli haberler (bkz. [NewsItem.isImportant]): büyük lansmanlar, geniş kitleyi ilgilendiren gelişmeler.
  important('Önemli'),

  /// Bu alandan haber bildirimi gelmez.
  off('Kapalı');

  const NotifyLevel(this.label);

  final String label;

  static NotifyLevel? fromName(String? name) => values.where((l) => l.name == name).firstOrNull;
}

/// Bildirim tercihleri: alan başına bildirim düzeyi ve Siber Güvenlik'teki kritik açık uyarıları. Telefonda saklanır;
/// uygulama içindeki bildirim listesi de telefon bildirimleri de (arka plan denetimi dahil) bu tercihlere uyar.
///
/// Varsayılan: haberlerde "Önemli", kritik açık uyarıları açık. Seçili alanların her yeni haberi bildirim olarak
/// geldiğinde günde onlarca bildirim oluyordu; önemli haberler günde birkaç tanedir.
@immutable
class NotificationPrefs {
  const NotificationPrefs({this.levels = const {}, this.securityAlerts = true});

  static const defaultLevel = NotifyLevel.important;

  static const levelsKey = 'techpulse_notify_levels';
  static const securityAlertsKey = 'techpulse_notify_security_alerts';

  /// Yalnızca varsayılandan farklı seçilen alanlar saklanır.
  final Map<Area, NotifyLevel> levels;

  /// Siber Güvenlik: aktif istismar edilen ve kritik puanlı açıkların uyarıları (haber bildirimlerinden bağımsız).
  final bool securityAlerts;

  NotifyLevel levelOf(Area area) => levels[area] ?? defaultLevel;

  /// Kritik güvenlik açığı uyarısı mı? (Veri hattının ürettiği "cve-…" kayıtları.)
  static bool isSecurityAlert(NewsItem item) => item.id.startsWith('cve-');

  /// Bu haber, alanı seçili kullanıcıya bildirilsin mi?
  bool wants(NewsItem item) {
    if (isSecurityAlert(item)) return securityAlerts;
    final area = item.area;
    if (area == null) return false;
    return switch (levelOf(area)) {
      NotifyLevel.all => true,
      NotifyLevel.important => item.isImportant,
      NotifyLevel.off => false,
    };
  }

  NotificationPrefs withLevel(Area area, NotifyLevel level) =>
      NotificationPrefs(levels: {...levels, area: level}, securityAlerts: securityAlerts);

  NotificationPrefs withSecurityAlerts(bool value) => NotificationPrefs(levels: levels, securityAlerts: value);

  static NotificationPrefs read(SharedPreferences prefs) {
    final levels = <Area, NotifyLevel>{};
    for (final entry in prefs.getStringList(levelsKey) ?? const <String>[]) {
      final parts = entry.split('=');
      if (parts.length != 2) continue;
      final area = Area.fromId(parts[0]);
      final level = NotifyLevel.fromName(parts[1]);
      if (area != null && level != null) levels[area] = level;
    }
    return NotificationPrefs(levels: levels, securityAlerts: prefs.getBool(securityAlertsKey) ?? true);
  }

  /// İki değer de hemen (aynı anda) yazılır: hemen ardından yapılan bildirim denetimi yeni tercihi okur.
  Future<void> write(SharedPreferences prefs) => Future.wait([
    prefs.setStringList(levelsKey, [for (final e in levels.entries) '${e.key.name}=${e.value.name}']),
    prefs.setBool(securityAlertsKey, securityAlerts),
  ]);

  /// "Tüm verileri sil": varsayılanlara dönülür.
  static Future<void> clear(SharedPreferences prefs) =>
      Future.wait([prefs.remove(levelsKey), prefs.remove(securityAlertsKey)]);
}
