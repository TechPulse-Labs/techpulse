import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' show sha1;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:techpulse/app.dart';
import 'package:techpulse/core/areas.dart';
import 'package:techpulse/core/config.dart';
import 'package:techpulse/core/format.dart';
import 'package:techpulse/data/backup.dart';
import 'package:techpulse/data/data_source.dart';
import 'package:techpulse/data/local_store.dart';
import 'package:techpulse/state/providers.dart';
import 'package:techpulse/ui/settings/settings_sheets.dart';
import 'package:techpulse/ui/widgets/common.dart';

String fixture(String name) => File('test/fixtures/$name').readAsStringSync();

Map<String, String> allFixtures() => {
  for (final name in ['news', 'weekly', 'cves']) '$name.json': fixture('$name.json'),
};

/// Sahte veri kaynağı: ağ yerine test/fixtures klasöründeki dosyaları döndürür.
class FakeSource implements DataSource {
  FakeSource(this.files, {this.offline = false});

  final Map<String, String> files;
  bool offline;
  int calls = 0;

  @override
  Future<String> getText(String path) async {
    calls++;
    if (offline) throw const AppException('İnternet bağlantısı kurulamadı.', kind: ErrorKind.offline);
    final body = files[path];
    if (body == null) throw const AppException('Veri henüz yayınlanmamış (404).', kind: ErrorKind.notFound);
    return body;
  }
}

/// Sahte yedek dosya işlemleri: kaydedilenleri bellekte tutar, seçilecek dosyayı testler verir.
class FakeBackupIo implements BackupIo {
  final Map<String, List<int>> saved = {};
  List<int>? toPick;

  @override
  Future<bool> save(String fileName, Uint8List bytes, String mimeType) async {
    saved[fileName] = bytes;
    return true;
  }

  @override
  Future<Uint8List?> pickJson() async => toPick == null ? null : Uint8List.fromList(toPick!);
}

Future<void> initTestLocale() async {
  Intl.defaultLocale = 'tr';
  await initializeDateFormatting('tr');
}

/// Test verisinin üretildiği ana yakın sabit bir an (13:30 UTC). Saat dilimi ne olursa olsun aynı andır;
/// selam her iki saat diliminde de "İyi günler" (Türkiye'de 16:30, CI'da 13:30).
final testNow = DateTime.utc(2026, 12, 3, 13, 30).toLocal();

/// Haber görselleri test/fixtures/images klasöründen okunur (adresin SHA-1 özetiyle).
ImageProvider? fixtureImage(String url) {
  final name = sha1.convert(utf8.encode(url)).toString().substring(0, 16);
  final file = File('test/fixtures/images/$name.jpg');
  return file.existsSync() ? FileImage(file) : null;
}

/// Fixture görsellerini test saatinin dışında çözüp önbelleğe alır; ekran görüntülerinde görseller hazır olur.
Future<void> preloadFixtureImages(WidgetTester tester) async {
  await tester.runAsync(() async {
    // Haber görselleri ve görseli olmayan haberlerde gösterilen alan kapakları önceden çözülür; yoksa ekran görüntüsü
    // görsel yüklenmeden alınabilir.
    final providers = <ImageProvider>[
      for (final file in Directory('test/fixtures/images').listSync().whereType<File>()) FileImage(file),
      for (final area in Area.values) AssetImage(AreaCover.asset(area)),
    ];
    for (final provider in providers) {
      final done = Completer<void>();
      final stream = provider.resolve(ImageConfiguration.empty);
      late final ImageStreamListener listener;
      listener = ImageStreamListener(
        (_, _) {
          if (!done.isCompleted) done.complete();
          stream.removeListener(listener);
        },
        onError: (_, _) {
          if (!done.isCompleted) done.complete();
        },
      );
      stream.addListener(listener);
      await done.future;
    }
  });
}

/// Uygulamayı sahte veriyle kurar. Varsayılan olarak tanıtım ekranı geçilmiş sayılır.
Future<Widget> buildTestApp({
  FakeSource? source,
  LocalStore? store,
  Widget? home,
  Map<String, Object> prefs = const {},
  bool onboarded = true,
  BackupIo? backup,
  bool images = false,
}) async {
  AppConfig.networkImages = false;
  AppConfig.imageOverride = images ? fixtureImage : null;
  AppConfig.appVersion = '5.3.0';
  // Açılış ekranı testlerde beklenmez (veri gelir gelmez kapanır); açılış ekranı testi süreyi kendisi verir.
  AppConfig.splashMinimum = Duration.zero;
  Fmt.now = () => testNow;
  SharedPreferences.setMockInitialValues({if (onboarded) PrefKeys.onboardingSeen: '1', ...prefs});
  final preferences = await SharedPreferences.getInstance();
  return ProviderScope(
    // Testlerde otomatik yeniden deneme kapalı: hata hemen görünsün, bekleyen zamanlayıcı kalmasın.
    retry: (retryCount, error) => null,
    overrides: [
      sharedPreferencesProvider.overrideWithValue(preferences),
      localStoreProvider.overrideWithValue(store ?? MemoryStore()),
      dataSourceProvider.overrideWithValue(source ?? FakeSource(allFixtures())),
      clockProvider.overrideWithValue(() => testNow),
      backupIoProvider.overrideWithValue(backup ?? FakeBackupIo()),
    ],
    child: TechPulseApp(home: home),
  );
}

/// Prototipteki telefon çerçevesinin boyutu (392 x 812 mantıksal piksel).
void usePhoneSize(WidgetTester tester, {double width = 392, double height = 812}) {
  tester.view.physicalSize = Size(width * 2, height * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
}

/// Zamanlayıcılar ve asenkron işler tamamlansın diye birkaç kare ilerletir.
Future<void> settle(WidgetTester tester, {int frames = 12}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Uygulamayla gelen yazı tiplerini test ortamına yükler; yoksa ekran görüntülerinde yazılar kutucuk olarak çizilir.
Future<void> loadAppFonts() async {
  final manifest = jsonDecode(await rootBundle.loadString('FontManifest.json')) as List<dynamic>;
  for (final entry in manifest) {
    final family = entry as Map<String, dynamic>;
    final loader = FontLoader(family['family'] as String);
    for (final font in family['fonts'] as List<dynamic>) {
      loader.addFont(rootBundle.load((font as Map<String, dynamic>)['asset'] as String));
    }
    await loader.load();
  }
}
