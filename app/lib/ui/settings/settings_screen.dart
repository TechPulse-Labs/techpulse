import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../background/notifier.dart';
import '../../core/areas.dart';
import '../../core/config.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../state/providers.dart';
import '../widgets/common.dart';
import 'settings_sheets.dart';

/// Telefonda tutulan veri: önbellek (akış ve görseller) ile kaydedilenler ve notlar.
class StorageSize {
  const StorageSize({required this.cacheBytes, required this.savedBytes, required this.savedCount});

  final int cacheBytes;
  final int savedBytes;
  final int savedCount;

  int get total => cacheBytes + savedBytes;
}

/// Görsel önbelleğinin klasörü (flutter_cache_manager varsayılanı).
Future<Directory?> imageCacheDir() async {
  try {
    final tmp = await getTemporaryDirectory();
    final dir = Directory(p.join(tmp.path, 'libCachedImageData'));
    return dir.existsSync() ? dir : null;
  } catch (_) {
    return null;
  }
}

Future<int> _dirBytes(Directory? dir) async {
  if (dir == null) return 0;
  var total = 0;
  try {
    await for (final entity in dir.list(recursive: true, followLinks: false)) {
      if (entity is File) total += await entity.length();
    }
  } catch (_) {
    // Okunamayan dosya boyuta katılmaz.
  }
  return total;
}

final storageSizeProvider = FutureProvider<StorageSize>((ref) async {
  final saved = ref.watch(savedListProvider);
  // Akış önbelleğe yazılınca yeniden hesaplanır.
  ref.watch(newsProvider.select((s) => s.value?.savedAt));
  final feed = await ref.watch(localStoreProvider).cacheBytes();
  final images = await _dirBytes(await imageCacheDir());
  return StorageSize(
    cacheBytes: feed + images,
    savedBytes: saved.fold(0, (sum, e) => sum + e.bytes),
    savedCount: saved.length,
  );
});

/// Telefonun bu uygulamanın bildirimlerine izin verip vermediği (bilinemiyorsa null).
final phoneNotificationsProvider = FutureProvider.autoDispose<bool?>((ref) => PhoneNotifications.enabled());

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late final TextEditingController _name = TextEditingController(text: ref.read(settingsProvider).name);
  final _nameFocus = FocusNode();
  final _scroll = ScrollController();
  // Telefonun bildirim ayarından dönünce izin durumu yeniden okunur.
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
    _nameFocus.addListener(() => setState(() {}));
    _lifecycle = AppLifecycleListener(onResume: () => ref.invalidate(phoneNotificationsProvider));
  }

  /// İzin yoksa önce sistemin izin penceresi; reddedilmişse ya da izin zaten varsa telefonun bu uygulama için
  /// bildirim ayarları açılır (orada kapatılabilir, kilit ekranında gösterme seçilebilir).
  Future<void> _phoneNotifications() async {
    final enabled = await PhoneNotifications.enabled();
    if (enabled == false && await PhoneNotifications.requestPermission()) {
      if (!mounted) return;
      ref.invalidate(phoneNotificationsProvider);
      ref.read(toastProvider.notifier).show('Telefon bildirimleri açıldı.');
      return;
    }
    final opened = await PhoneNotifications.openSettings();
    if (!mounted) return;
    if (!opened) {
      ref
          .read(toastProvider.notifier)
          .show('Bildirim ayarları açılamadı; telefonun Ayarlar → Uygulamalar → TechPulse bölümüne bakın.');
    }
    ref.invalidate(phoneNotificationsProvider);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _name.dispose();
    _nameFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _saveName() {
    final name = ref.read(settingsProvider.notifier).setName(_name.text);
    _name.value = TextEditingValue(
      text: name,
      selection: TextSelection.collapsed(offset: name.length),
    );
    FocusScope.of(context).unfocus();
    ref.read(toastProvider.notifier).show(name.isNotEmpty ? 'İsminiz kaydedildi: $name' : 'İsim bilgisi temizlendi.');
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final settings = ref.watch(settingsProvider);
    listenTabTop(ref, AppTab.settings, _scroll);
    // Kayıtlı isim başka yerden değişince (ilk açılıştaki tercih ekranı, "Tüm verileri sil") kutu da güncellenir;
    // kullanıcı o an kutuya yazıyorsa yazdığına dokunulmaz.
    ref.listen(settingsProvider.select((s) => s.name), (previous, next) {
      if (!_nameFocus.hasFocus && _name.text != next) {
        _name.value = TextEditingValue(
          text: next,
          selection: TextSelection.collapsed(offset: next.length),
        );
      }
    });
    final storage = ref.watch(storageSizeProvider).value;
    final interests = settings.interests;
    final summary = interests.length == Area.values.length
        ? 'Tüm alanlar (8)'
        : interests.isEmpty
        ? 'Hiçbiri seçilmedi'
        : interests.map((a) => a.label).join(', ');

    final card = BoxDecoration(
      color: t.c.bgCard,
      borderRadius: BorderRadius.circular(t.rem(1)),
      border: Border.all(color: t.c.border),
    );
    final label = t.text(t.rem(0.75), weight: FontWeight.w600, height: 1 / 0.75);
    final gap = SizedBox(height: t.rem(1));

    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
      child: CustomScrollView(
        controller: _scroll,
        physics: const ClampingScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          PinnedHeaderSliver(
            child: Container(
              padding: EdgeInsets.fromLTRB(t.rem(1.25), t.rem(0.75), t.rem(1.25), t.rem(0.75)),
              decoration: BoxDecoration(
                color: t.c.bgApp,
                border: Border(bottom: BorderSide(color: t.c.border)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ayarlar',
                    style: t.text(t.rem(1.125), weight: FontWeight.w700, tracking: Tp.tight, height: 1.75 / 1.125),
                  ),
                  Text('Tüm tercihler yalnızca bu cihazda saklanır', style: t.text(11, color: t.c.textMuted)),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(t.rem(1.25), t.rem(1), t.rem(1.25), 0),
            sliver: SliverList.list(
              children: [
                // İsim
                Container(
                  padding: EdgeInsets.all(t.rem(0.875)),
                  decoration: card,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text('İsminiz', style: label)),
                          Text('${_name.text.length} / 42 karakter', style: t.mono(10, color: t.c.textMuted)),
                        ],
                      ),
                      SizedBox(height: t.rem(0.5)),
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              decoration: BoxDecoration(
                                color: t.c.bgSubtle,
                                borderRadius: BorderRadius.circular(t.rem(0.75)),
                                border: Border.all(color: _nameFocus.hasFocus ? t.c.accent : t.c.border),
                              ),
                              child: TextField(
                                controller: _name,
                                focusNode: _nameFocus,
                                maxLength: 42,
                                maxLengthEnforcement: MaxLengthEnforcement.enforced,
                                textCapitalization: TextCapitalization.words,
                                textInputAction: TextInputAction.done,
                                onSubmitted: (_) => _saveName(),
                                style: t.text(t.rem(0.75), height: 1 / 0.75),
                                cursorColor: t.c.accent,
                                decoration: InputDecoration(
                                  isDense: true,
                                  counterText: '',
                                  border: InputBorder.none,
                                  hintText: 'Ad, ikinci ad ve soyadınız...',
                                  hintStyle: t.text(
                                    t.rem(0.75),
                                    color: t.c.textMuted.withValues(alpha: 0.75),
                                    height: 1 / 0.75,
                                  ),
                                  contentPadding: EdgeInsets.symmetric(horizontal: t.rem(0.75), vertical: t.rem(0.5)),
                                  suffixIcon: ClearTextButton(controller: _name, focusNode: _nameFocus),
                                  suffixIconConstraints: const BoxConstraints(),
                                ),
                              ),
                            ),
                          ),
                          SizedBox(width: t.rem(0.5)),
                          Press(
                            onTap: _saveName,
                            pressedOpacity: 0.9,
                            child: Container(
                              padding: EdgeInsets.symmetric(horizontal: t.rem(0.75), vertical: t.rem(0.5)),
                              decoration: BoxDecoration(
                                color: t.c.accent,
                                borderRadius: BorderRadius.circular(t.rem(0.75)),
                              ),
                              child: Text(
                                'Kaydet',
                                style: t.text(
                                  11,
                                  weight: FontWeight.w600,
                                  color: t.c.accentContrast,
                                  height: t.rem(1) / 11,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                gap,
                // İlgi alanları
                Press(
                  onTap: () => showInterestsSheet(context),
                  pressedOpacity: 0.9,
                  child: Container(
                    padding: EdgeInsets.all(t.rem(0.875)),
                    decoration: card,
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('İlgilendiğiniz Alanlar', style: label),
                              SizedBox(height: t.rem(0.125)),
                              Text(
                                summary,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: t.text(11, color: t.c.textMuted),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(width: t.rem(0.75)),
                        Text(
                          '›',
                          style: t.text(t.rem(0.875), weight: FontWeight.w600, color: t.c.textMuted),
                        ),
                      ],
                    ),
                  ),
                ),
                gap,
                // Görünüm modu
                Container(
                  padding: EdgeInsets.all(t.rem(0.875)),
                  decoration: card,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Görünüm Modu', style: label),
                      Text('Tema tercihini seçin', style: t.text(10.5, color: t.c.textMuted)),
                      SizedBox(height: t.rem(0.75)),
                      Row(
                        children: [
                          for (final (mode, text) in const [
                            (ThemeMode.system, 'Sistem'),
                            (ThemeMode.light, 'Aydınlık'),
                            (ThemeMode.dark, 'Karanlık'),
                          ]) ...[
                            if (mode != ThemeMode.system) SizedBox(width: t.rem(0.375)),
                            Expanded(
                              child: ChoiceButton(
                                label: text,
                                selected: settings.themeMode == mode,
                                expand: true,
                                padding: EdgeInsets.symmetric(vertical: t.rem(0.5)),
                                onTap: () => ref.read(settingsProvider.notifier).setTheme(mode),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                gap,
                // Liste
                Container(
                  decoration: card,
                  child: Column(
                    children: [
                      _Row(
                        first: true,
                        onTap: () => showFontSheet(context),
                        title: 'Yazı boyutu',
                        trailing: Text(
                          '${settings.font.label} ›',
                          style: t.mono(t.rem(0.75), color: t.c.accent, height: 1 / 0.75),
                        ),
                      ),
                      _Row(
                        onTap: _phoneNotifications,
                        title: 'Telefon bildirimleri',
                        trailing: Text(
                          switch (ref.watch(phoneNotificationsProvider).value) {
                            true => 'Açık ›',
                            false => 'Kapalı ›',
                            null => '›',
                          },
                          style: t.mono(t.rem(0.75), color: t.c.accent, height: 1 / 0.75),
                        ),
                      ),
                      _Row(
                        title: 'Orijinal başlığı da göster',
                        trailing: TpToggle(
                          value: settings.showOriginalTitle,
                          onChanged: (v) => ref.read(settingsProvider.notifier).setShowOriginalTitle(v),
                        ),
                      ),
                      _Row(
                        onTap: () => showHistorySheet(context),
                        title: 'Okuma geçmişi',
                        trailing: Text(
                          '${ref.watch(historyProvider).value?.length ?? 0} haber ›',
                          style: t.mono(t.rem(0.75), color: t.c.accent, height: 1 / 0.75),
                        ),
                      ),
                      _Row(
                        onTap: () => showStorageSheet(context),
                        title: 'Tutulan veri',
                        trailing: Text(
                          '${Fmt.mb(storage?.total ?? 0)} MB ›',
                          style: t.mono(t.rem(0.75), color: t.c.textMuted, height: 1 / 0.75),
                        ),
                      ),
                      _Row(
                        onTap: () => showDeleteSheet(context),
                        title: 'Tüm verileri sil',
                        color: t.c.red600,
                        trailing: Text(
                          '›',
                          style: t.text(t.rem(0.75), weight: FontWeight.w600, color: t.c.red600, height: 1 / 0.75),
                        ),
                      ),
                      _Row(
                        onTap: () => showAboutSheet(context),
                        title: 'Hakkında',
                        trailing: Text(
                          'TechPulse v${AppConfig.appVersion} ›',
                          style: t.mono(t.rem(0.75), color: t.c.textMuted, height: 1 / 0.75),
                        ),
                      ),
                    ],
                  ),
                ),
                const BottomSpacer(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.title, required this.trailing, this.onTap, this.first = false, this.color});

  final String title;
  final Widget trailing;
  final VoidCallback? onTap;
  final bool first;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final row = Container(
      padding: EdgeInsets.all(t.rem(0.875)),
      decoration: BoxDecoration(
        border: first ? null : Border(top: BorderSide(color: t.c.border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: t.text(t.rem(0.75), weight: FontWeight.w600, color: color, height: 1 / 0.75),
            ),
          ),
          trailing,
        ],
      ),
    );
    return onTap == null ? row : Press(onTap: onTap, pressedOpacity: 0.85, child: row);
  }
}
