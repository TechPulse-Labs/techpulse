import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/areas.dart';
import '../../core/config.dart';
import '../../core/format.dart';
import '../../core/links.dart';
import '../../core/theme.dart';
import '../../core/update_check.dart';
import '../../data/backup.dart';
import '../../data/local_store.dart';
import '../../state/custom_areas.dart';
import '../../state/notification_prefs.dart';
import '../../state/providers.dart';
import '../../background/notifier.dart';
import '../topic_picker.dart';
import '../update_sheet.dart';
import '../widgets/common.dart';
import '../widgets/sheet.dart';
import 'settings_screen.dart';

/// Haber görsellerinin önbelleğini boşaltır (testlerde görseller ağdan yüklenmediği için atlanır).
Future<void> _clearImageCache() async {
  if (!AppConfig.networkImages) return;
  try {
    await DefaultCacheManager().emptyCache();
  } catch (_) {
    // Görsel önbelleği yoksa yok sayılır.
  }
}

/// Yedekleme dosya işlemleri (testlerde sahtesi verilir).
final backupIoProvider = Provider<BackupIo>((ref) => const FilePickerBackupIo());

Widget _subpage(BuildContext context, String title, List<Widget> children) {
  final t = context.tp;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      SheetHeader(title: title, actions: [SheetAction('Kapat', () => Navigator.of(context).pop())]),
      SizedBox(height: t.rem(1)),
      DefaultTextStyle.merge(
        style: t.text(t.rem(0.75), height: 1 / 0.75),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < children.length; i++) ...[if (i > 0) SizedBox(height: t.rem(0.75)), children[i]],
          ],
        ),
      ),
    ],
  );
}

// ---------------------------------------------------------------------------
// Yazı boyutu
// ---------------------------------------------------------------------------

Future<void> showFontSheet(BuildContext context) => showTpSheet(context, builder: (_) => const _FontBody());

class _FontBody extends ConsumerWidget {
  const _FontBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tp;
    final current = ref.watch(settingsProvider.select((s) => s.font));
    return _subpage(context, 'Yazı Boyutu', [
      Container(
        padding: EdgeInsets.all(t.rem(0.75)),
        decoration: BoxDecoration(
          color: t.c.bgSubtle,
          borderRadius: BorderRadius.circular(t.rem(0.75)),
          border: Border.all(color: t.c.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MonoLabel('Canlı Önizleme', color: t.c.accent, weight: FontWeight.w600),
            SizedBox(height: t.rem(0.25)),
            Text(
              'Seçtiğiniz yazı boyutu ana akıştaki başlıklara ve makale okuma metinlerine anında uygulanır.',
              style: t.text(t.rem(0.875), color: t.c.textMuted, height: 1.625),
            ),
          ],
        ),
      ),
      Column(
        children: [
          for (final f in FontScale.values) ...[
            if (f != FontScale.small) SizedBox(height: t.rem(0.5)),
            Press(
              onTap: () => ref.read(settingsProvider.notifier).setFont(f),
              pressedOpacity: 0.85,
              child: Container(
                width: double.infinity,
                padding: EdgeInsets.all(t.rem(0.75)),
                decoration: BoxDecoration(
                  color: current == f ? t.c.accentSoft : null,
                  borderRadius: BorderRadius.circular(t.rem(0.75)),
                  border: Border.all(color: current == f ? t.c.accent : t.c.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        f.label,
                        style: t.text(
                          t.rem(0.75),
                          weight: current == f ? FontWeight.w700 : FontWeight.w400,
                          color: current == f ? t.c.accent : t.c.textMain,
                          height: 1 / 0.75,
                        ),
                      ),
                    ),
                    if (current == f)
                      Text(
                        '✓',
                        style: t.text(t.rem(0.75), weight: FontWeight.w700, color: t.c.accent, height: 1 / 0.75),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    ]);
  }
}

// ---------------------------------------------------------------------------
// Tutulan veri ve yedekleme
// ---------------------------------------------------------------------------

Future<void> showStorageSheet(BuildContext context) => showTpSheet(context, builder: (_) => const _StorageBody());

class _StorageBody extends ConsumerStatefulWidget {
  const _StorageBody();

  @override
  ConsumerState<_StorageBody> createState() => _StorageBodyState();
}

class _StorageBodyState extends ConsumerState<_StorageBody> {
  String? _status;

  DateTime get _now => ref.read(clockProvider)();

  Future<void> _exportJson() async {
    final entries = ref.read(savedListProvider);
    final now = _now;
    final json = buildBackupJson(
      interests: ref.read(settingsProvider).interests,
      customAreas: ref.read(customAreasProvider),
      entries: entries,
      now: now,
      version: AppConfig.appVersion,
    );
    final name = backupFileName(now);
    try {
      final ok = await ref.read(backupIoProvider).save(name, Uint8List.fromList(utf8.encode(json)), 'application/json');
      if (ok && mounted) setState(() => _status = 'JSON yedeği hazırlandı: $name (${entries.length} kayıt).');
    } catch (_) {
      if (mounted) setState(() => _status = 'Yedek dosyası kaydedilemedi.');
    }
  }

  Future<void> _exportPdf() async {
    final entries = ref.read(savedListProvider);
    final now = _now;
    final name = pdfFileName(now);
    try {
      final bytes = await buildNotesPdf(entries, now);
      final ok = await ref.read(backupIoProvider).save(name, bytes, 'application/pdf');
      if (ok && mounted) setState(() => _status = 'PDF arşivi hazırlandı: $name (${entries.length} kayıt).');
    } catch (_) {
      if (mounted) setState(() => _status = 'PDF dosyası oluşturulamadı.');
    }
  }

  Future<void> _restore() async {
    try {
      final bytes = await ref.read(backupIoProvider).pickJson();
      if (bytes == null) return;
      final backup = parseBackup(utf8.decode(bytes), _now);
      await ref.read(savedProvider.notifier).restore(backup.entries);
      if (backup.interests != null) ref.read(settingsProvider.notifier).setInterests(backup.interests!);
      if (backup.customAreas != null) ref.read(customAreasProvider.notifier).set(backup.customAreas!);
      if (mounted) setState(() => _status = 'Yedek başarıyla geri yüklendi (${backup.entries.length} kayıt).');
    } catch (_) {
      if (mounted) setState(() => _status = 'Geçersiz yedek dosyası. Lütfen TechPulse JSON yedeği seçin.');
    }
  }

  Future<void> _clearCache() async {
    await ref.read(localStoreProvider).clearCache();
    await _clearImageCache();
    ref.invalidate(storageSizeProvider);
    if (!mounted) return;
    Navigator.of(context).pop();
    ref.read(toastProvider.notifier).show('Önbellek temizlendi.');
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final size = ref.watch(storageSizeProvider).value;
    final saved = ref.watch(savedListProvider);
    Widget row(String label, String value) => Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: t.text(t.rem(0.75), color: t.c.textMuted, height: 1 / 0.75),
          ),
        ),
        Text(
          value,
          style: t.mono(t.rem(0.75), weight: FontWeight.w600, height: 1 / 0.75),
        ),
      ],
    );
    Widget exportButton(String title, String sub, VoidCallback onTap) => Expanded(
      child: Press(
        onTap: onTap,
        pressedOpacity: 0.85,
        child: Container(
          padding: EdgeInsets.all(t.rem(0.625)),
          decoration: BoxDecoration(
            color: t.c.bgCard,
            borderRadius: BorderRadius.circular(t.rem(0.75)),
            border: Border.all(color: t.c.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: t.text(t.rem(0.75), weight: FontWeight.w700, color: t.c.accent, height: 1 / 0.75),
              ),
              SizedBox(height: t.rem(0.125)),
              Text(sub, style: t.text(10, color: t.c.textMuted)),
            ],
          ),
        ),
      ),
    );
    return _subpage(context, 'Tutulan Veri ve Yedekleme', [
      Container(
        padding: EdgeInsets.all(t.rem(0.875)),
        decoration: BoxDecoration(
          color: t.c.bgSubtle,
          borderRadius: BorderRadius.circular(t.rem(0.75)),
          border: Border.all(color: t.c.border),
        ),
        child: Column(
          children: [
            row('Önbellek makaleler', '${Fmt.mb(size?.cacheBytes ?? 0)} MB'),
            SizedBox(height: t.rem(0.375)),
            row('Kaydedilenler ve notlar (${saved.length} kayıt)', '${Fmt.mb(size?.savedBytes ?? 0)} MB'),
          ],
        ),
      ),
      Padding(
        padding: EdgeInsets.only(top: t.rem(0.25)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const MonoLabel('Yedeği Dışa Aktar', size: 10.5),
            SizedBox(height: t.rem(0.5)),
            Row(
              children: [
                exportButton('JSON Yedeği', 'Yeni telefona aktarım için', _exportJson),
                SizedBox(width: t.rem(0.5)),
                exportButton('PDF Oluştur', 'Okunabilir not arşivi', _exportPdf),
              ],
            ),
          ],
        ),
      ),
      Padding(
        padding: EdgeInsets.only(top: t.rem(0.25)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const MonoLabel('Yedekten Geri Yükle', size: 10.5),
            SizedBox(height: t.rem(0.5)),
            Press(
              onTap: _restore,
              pressedOpacity: 0.9,
              child: Container(
                padding: EdgeInsets.symmetric(vertical: t.rem(0.625)),
                decoration: BoxDecoration(
                  color: t.c.accentSoft,
                  borderRadius: BorderRadius.circular(t.rem(0.75)),
                  border: Border.all(color: t.c.accent),
                ),
                alignment: Alignment.center,
                child: Text(
                  'Yedek Dosyası Seç ve Geri Yükle (.json)',
                  style: t.text(t.rem(0.75), weight: FontWeight.w600, color: t.c.accent, height: 1 / 0.75),
                ),
              ),
            ),
            if (_status != null) ...[
              SizedBox(height: t.rem(0.5) + t.rem(0.125)),
              Text(
                _status!,
                textAlign: TextAlign.center,
                style: t.mono(11, color: t.c.accent),
              ),
            ],
          ],
        ),
      ),
      PrimaryButton(
        label: 'Önbelleği Temizle',
        weight: FontWeight.w600,
        verticalPadding: t.rem(0.625),
        onTap: _clearCache,
      ),
    ]);
  }
}

// ---------------------------------------------------------------------------
// Tüm verileri sil
// ---------------------------------------------------------------------------

Future<void> showDeleteSheet(BuildContext context) => showTpSheet(context, builder: (_) => const _DeleteBody());

class _DeleteBody extends ConsumerWidget {
  const _DeleteBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tp;
    return _subpage(context, 'Tüm Verileri Sil', [
      Text(
        'Bu cihazdaki tüm kaydedilen makaleler, satır arası notlar, okuma geçmişi ve alan tercihleri kalıcı olarak silinecek.',
        style: t.text(t.rem(0.75), color: t.c.textMuted, height: 1.625),
      ),
      PrimaryButton(
        label: 'Evet, Tüm Verileri Sil',
        weight: FontWeight.w600,
        verticalPadding: t.rem(0.625),
        color: t.c.danger,
        textColor: Colors.white,
        onTap: () async {
          await ref.read(savedProvider.notifier).clear();
          await ref.read(historyProvider.notifier).clear();
          ref.read(settingsProvider.notifier).resetPreferences();
          ref.read(customAreasProvider.notifier).clear();
          ref.read(notificationPrefsProvider.notifier).reset();
          await ref.read(localStoreProvider).clearCache();
          await _clearImageCache();
          ref.invalidate(storageSizeProvider);
          if (!context.mounted) return;
          Navigator.of(context).pop();
          ref.read(toastProvider.notifier).show('Tüm kayıtlar, notlar, okuma geçmişi ve tercihler sıfırlandı.');
        },
      ),
    ]);
  }
}

// ---------------------------------------------------------------------------
// Okuma geçmişi
// ---------------------------------------------------------------------------

Future<void> showHistorySheet(BuildContext context) =>
    showTpSheet(context, maxHeightFactor: 0.85, builder: (_) => const _HistoryBody());

class _HistoryBody extends ConsumerWidget {
  const _HistoryBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tp;
    final entries = ref.watch(historyProvider).value ?? const <HistoryEntry>[];
    return _subpage(context, 'Okuma Geçmişi', [
      Text(
        'Son okuduğunuz $historyLimit haber yalnızca bu cihazda saklanır. Kaydetmeyi unuttuğunuz bir haberi buradan '
        'yeniden açabilirsiniz.',
        style: t.text(t.rem(0.75), color: t.c.textMuted, height: 1.625),
      ),
      if (entries.isEmpty)
        Padding(
          padding: EdgeInsets.symmetric(vertical: t.rem(1.5)),
          child: Text(
            'Henüz okunan haber yok.',
            textAlign: TextAlign.center,
            style: t.text(t.rem(0.75), color: t.c.textMuted, height: 1.6),
          ),
        )
      else ...[
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(t.rem(0.875)),
            border: Border.all(color: t.c.border),
          ),
          child: Column(
            children: [
              for (var i = 0; i < entries.length; i++)
                Press(
                  onTap: () {
                    Navigator.of(context).pop();
                    ref.read(navProvider.notifier).openDetail(entries[i].item);
                  },
                  pressedOpacity: 0.85,
                  semanticLabel: entries[i].item.title,
                  child: Container(
                    padding: EdgeInsets.all(t.rem(0.75)),
                    decoration: BoxDecoration(
                      border: i == 0 ? null : Border(top: BorderSide(color: t.c.border)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            if (entries[i].item.area != null) AreaBadge(entries[i].item.area!),
                            const Spacer(),
                            Text('${Fmt.ago(entries[i].readAt)} okundu', style: t.mono(10, color: t.c.textMuted)),
                          ],
                        ),
                        SizedBox(height: t.rem(0.375)),
                        Text(entries[i].item.title, style: t.text(t.rem(0.8125), weight: FontWeight.w600, height: 1.4)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        Press(
          onTap: () async {
            await ref.read(historyProvider.notifier).clear();
            ref.read(toastProvider.notifier).show('Okuma geçmişi temizlendi.');
          },
          child: Text(
            'Geçmişi temizle',
            textAlign: TextAlign.center,
            style: t.mono(11, color: t.c.red500, weight: FontWeight.w600),
          ),
        ),
      ],
    ]);
  }
}

// ---------------------------------------------------------------------------
// Hakkında
// ---------------------------------------------------------------------------

Future<void> showAboutSheet(BuildContext context) => showTpSheet(context, builder: (_) => const _AboutBody());

class _AboutBody extends ConsumerStatefulWidget {
  const _AboutBody();

  @override
  ConsumerState<_AboutBody> createState() => _AboutBodyState();
}

class _AboutBodyState extends ConsumerState<_AboutBody> {
  bool _checking = false;
  String? _status;

  /// 6 saat sınırını beklemeden GitHub'a sorar; yeni derleme varsa "Yeni sürüm var" penceresi açılır.
  Future<void> _checkUpdates() async {
    if (_checking) return;
    setState(() {
      _checking = true;
      _status = null;
    });
    final result = await UpdateCheck.checkNow(ref.read(sharedPreferencesProvider));
    if (!mounted) return;
    setState(() {
      _checking = false;
      _status = switch (result.status) {
        UpdateStatus.newer => 'Derleme ${result.build} yayımlandı.',
        UpdateStatus.upToDate => 'En güncel sürümü kullanıyorsunuz.',
        UpdateStatus.failed => 'Denetlenemedi; internet bağlantınızı kontrol edip tekrar deneyin.',
        UpdateStatus.localBuild =>
          'Bu bir geliştirme derlemesi; güncellemeyi aşağıdan son sürümü indirerek alabilirsiniz.',
      };
    });
    if (result.status == UpdateStatus.newer) await showUpdateSheet(context, result.build!);
  }

  /// APK'yı tarayıcıda indirir; açılamazsa sürüm sayfası denenir.
  Future<void> _download() async {
    for (final url in [UpdateCheck.apkDownload, UpdateCheck.releasePage]) {
      final uri = webUri(url);
      if (uri == null) continue;
      try {
        if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
      } catch (_) {}
    }
    if (mounted) ref.read(toastProvider.notifier).show('İndirme bağlantısı açılamadı.');
  }

  Widget _button(String label, VoidCallback onTap, {Color? color}) {
    final t = context.tp;
    return Press(
      onTap: onTap,
      pressedOpacity: 0.85,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: EdgeInsets.symmetric(vertical: t.rem(0.625)),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(t.rem(0.75)),
          border: Border.all(color: t.c.border),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: t.text(t.rem(0.75), weight: FontWeight.w600, color: color, height: 1 / 0.75),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final body = t.text(t.rem(0.75), color: t.c.textMuted, height: 1.625);
    return _subpage(context, 'Hakkında', [
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text.rich(
            TextSpan(
              style: body,
              children: const [
                TextSpan(
                  text: 'TechPulse',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(
                  text:
                      ', dünya genelindeki teknoloji kaynaklarını sizin için takip eder ve öne çıkan gelişmeleri anlaşılır bir Türkçeyle özetler. Her haberde konuyu bilmeyenler için sade bir anlatım, isteyenler için teknik ayrıntılar, metinde geçen kavramların açıklamaları, olayın arka planı ve haberin aslına bağlantı bulunur.',
                ),
              ],
            ),
          ),
          SizedBox(height: t.rem(0.625)),
          Text(
            'Hesap açmanız gerekmez. Seçtiğiniz alanlar, kaydettiğiniz haberler ve notlarınız yalnızca bu cihazda saklanır.',
            style: body,
          ),
          SizedBox(height: t.rem(0.625)),
          Text(
            'Özetlenen haberlerin tüm hakları ilgili yayıncılara aittir. Her haberin orijinaline tek dokunuşla ulaşabilirsiniz.',
            style: body,
          ),
        ],
      ),
      Container(
        padding: EdgeInsets.only(top: t.rem(0.25)),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: t.c.border)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text('Uygulama Sürümü', style: t.mono(11, color: t.c.textMuted)),
            ),
            Text(
              AppConfig.buildNumber > 0
                  ? 'Sürüm ${AppConfig.appVersion} · Derleme ${AppConfig.buildNumber}'
                  : 'Sürüm ${AppConfig.appVersion} · yerel derleme',
              style: t.mono(11, weight: FontWeight.w600, color: t.c.accent),
            ),
          ],
        ),
      ),
      _button(_checking ? 'Denetleniyor…' : 'Güncellemeleri kontrol et', _checkUpdates, color: t.c.accent),
      if (_status != null)
        Text(
          _status!,
          textAlign: TextAlign.center,
          style: t.text(11, color: t.c.textMuted, height: 1.5),
        ),
      _button('Son sürümü indir (APK)', _download),
      _button('Başlangıç Tanıtımını Tekrar Gör', () {
        Navigator.of(context).pop();
        ref.read(navProvider.notifier).selectTab(AppTab.home);
        ref.read(settingsProvider.notifier).showOnboarding();
      }),
    ]);
  }
}

// ---------------------------------------------------------------------------
// İlgilendiğiniz alanlar
// ---------------------------------------------------------------------------

Future<void> showInterestsSheet(BuildContext context) =>
    showTpSheet(context, maxHeightFactor: 0.8, builder: (_) => const _InterestsBody());

class _InterestsBody extends ConsumerStatefulWidget {
  const _InterestsBody();

  @override
  ConsumerState<_InterestsBody> createState() => _InterestsBodyState();
}

class _InterestsBodyState extends ConsumerState<_InterestsBody> {
  late Set<Area> _draft = {...ref.read(settingsProvider).interests};

  /// Kendi alanları ("+ Kendi alanını ekle"); "Seçimi Kaydet" ile kaydedilir.
  late List<CustomArea> _custom = [...ref.read(customAreasProvider)];

  Future<void> _addTopics() async {
    final result = await showTopicPicker(context, selected: _custom, areas: _draft);
    if (result == null || !mounted) return;
    setState(() => _custom = [...result]);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetHeader(
          title: 'İlgilendiğiniz Alanlar',
          subtitle: 'Ana akışınız seçtiğiniz alanlara göre sıralanır',
          actions: [SheetAction('Vazgeç', () => Navigator.of(context).pop())],
        ),
        SizedBox(height: t.rem(1)),
        Container(
          padding: EdgeInsets.only(top: t.rem(0.125), bottom: t.rem(0.625)),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: t.c.border)),
          ),
          child: Row(
            children: [
              Press(
                onTap: () => setState(() => _draft = {...Area.values}),
                child: Text(
                  'Tümünü seç',
                  style: t.mono(11, weight: FontWeight.w600, color: t.c.accent),
                ),
              ),
              const Spacer(),
              Press(
                onTap: () => setState(() {
                  _draft = {};
                  _custom = [];
                }),
                child: Text('Seçimi kaldır', style: t.mono(11, color: t.c.textMuted)),
              ),
            ],
          ),
        ),
        SizedBox(height: t.rem(1)),
        Wrap(
          spacing: t.rem(0.5),
          runSpacing: t.rem(0.5),
          children: [
            for (final area in Area.topicOrder)
              ChoiceButton(
                label: area.label,
                selected: _draft.contains(area),
                selectedBorder: true,
                fontSize: 11.5,
                radius: t.rem(0.75),
                padding: EdgeInsets.symmetric(horizontal: t.rem(0.75), vertical: t.rem(0.375)),
                onTap: () => setState(() => _draft.contains(area) ? _draft.remove(area) : _draft.add(area)),
              ),
          ],
        ),
        SizedBox(height: t.rem(1.125)),
        Text(
          'KENDİ ALANLARINIZ',
          style: t.text(t.rem(0.625), weight: FontWeight.w700, tracking: Tp.wider, color: t.c.textMuted, height: 1.6),
        ),
        Text(
          'Listede olmayan bir konuyu (ör. Node.js, NoSQL) ekleyin; o konudaki haberler sizin için ayrılır.',
          style: t.text(10.5, color: t.c.textMuted, height: 1.5),
        ),
        SizedBox(height: t.rem(0.5)),
        Wrap(
          spacing: t.rem(0.5),
          runSpacing: t.rem(0.5),
          children: [
            for (final custom in _custom)
              CustomAreaChip(
                label: custom.label,
                fontSize: 11.5,
                onRemove: () => setState(() => _custom = _custom.where((c) => c.id != custom.id).toList()),
              ),
            AddTopicChip(onTap: _addTopics, fontSize: 11.5),
          ],
        ),
        SizedBox(height: t.rem(1)),
        PrimaryButton(
          label: 'Seçimi Kaydet',
          onTap: () {
            ref.read(settingsProvider.notifier).setInterests(_draft);
            ref.read(customAreasProvider.notifier).set(_custom);
            Navigator.of(context).pop();
          },
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Bildirimler
// ---------------------------------------------------------------------------

/// Bildirim tercihleri: telefon izni, Siber Güvenlik'te kritik açık uyarıları ve seçili her alan için hangi
/// haberlerin bildirim olarak geleceği (Tümü / Önemli / Kapalı).
Future<void> showNotificationSheet(BuildContext context) =>
    showTpSheet(context, maxHeightFactor: 0.88, builder: (_) => const _NotificationBody());

class _NotificationBody extends ConsumerStatefulWidget {
  const _NotificationBody();

  @override
  ConsumerState<_NotificationBody> createState() => _NotificationBodyState();
}

class _NotificationBodyState extends ConsumerState<_NotificationBody> {
  // Telefonun bildirim ayarından dönünce izin durumu yeniden okunur.
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () => ref.invalidate(phoneNotificationsProvider));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  /// İzin yoksa önce sistemin izin penceresi; reddedilmişse ya da izin zaten varsa telefonun bu uygulama için
  /// bildirim ayarları açılır (ses, kilit ekranında gösterme).
  Future<void> _phoneSettings() async {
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
  Widget build(BuildContext context) {
    final t = context.tp;
    final prefs = ref.watch(notificationPrefsProvider);
    final interests = ref.watch(settingsProvider.select((s) => s.interests));
    final phone = ref.watch(phoneNotificationsProvider).value;
    final card = BoxDecoration(
      color: t.c.bgSubtle,
      borderRadius: BorderRadius.circular(t.rem(0.75)),
      border: Border.all(color: t.c.border),
    );
    final muted = t.text(t.rem(0.6875), color: t.c.textMuted, height: 1.5);
    final title = t.text(t.rem(0.8125), weight: FontWeight.w600, height: 1.3);

    Widget levels(Area area) => Row(
      children: [
        for (final level in NotifyLevel.values) ...[
          if (level != NotifyLevel.all) SizedBox(width: t.rem(0.375)),
          Expanded(
            child: ChoiceButton(
              label: level.label,
              selected: prefs.levelOf(area) == level,
              expand: true,
              padding: EdgeInsets.symmetric(vertical: t.rem(0.4375)),
              onTap: () => ref.read(notificationPrefsProvider.notifier).setLevel(area, level),
            ),
          ),
        ],
      ],
    );

    return _subpage(context, 'Bildirimler', [
      Text(
        'Seçtiğiniz alanlardan hangi haberlerin telefonunuza bildirim olarak geleceğini seçin. Uygulamadaki '
        'bildirim listesi de bu seçime uyar.',
        style: t.text(t.rem(0.75), color: t.c.textMuted, height: 1.625),
      ),
      // Telefon izni
      Press(
        onTap: _phoneSettings,
        pressedOpacity: 0.85,
        child: Container(
          padding: EdgeInsets.all(t.rem(0.75)),
          decoration: card.copyWith(
            color: phone == false ? t.c.accentSoft : null,
            border: Border.all(color: phone == false ? t.c.accent : t.c.border),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Telefon bildirimleri', style: title),
                    SizedBox(height: t.rem(0.125)),
                    Text(switch (phone) {
                      false => 'Kapalı: hiçbir bildirim telefonunuza gelmez. Açmak için dokunun.',
                      true => 'Açık. Ses ve kilit ekranı ayarları için dokunun.',
                      null => 'Telefonun bildirim ayarlarını açmak için dokunun.',
                    }, style: muted),
                  ],
                ),
              ),
              SizedBox(width: t.rem(0.5)),
              Text(switch (phone) {
                true => 'Açık ›',
                false => 'Aç ›',
                null => '›',
              }, style: t.mono(t.rem(0.75), weight: FontWeight.w600, color: t.c.accent, height: 1 / 0.75)),
            ],
          ),
        ),
      ),
      if (interests.isEmpty)
        Text(
          'Henüz alan seçmediniz. Ayarlar → İlgilendiğiniz Alanlar bölümünden alan seçince burada her alan için '
          'bildirim tercihi yapabilirsiniz.',
          style: muted,
        ),
      for (final area in interests)
        Container(
          padding: EdgeInsets.all(t.rem(0.75)),
          decoration: card,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(area.label, style: title),
              if (area == Area.security) ...[
                SizedBox(height: t.rem(0.5)),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Kritik açık uyarıları', style: t.text(t.rem(0.75), weight: FontWeight.w600)),
                          SizedBox(height: t.rem(0.125)),
                          Text(
                            'Aktif olarak istismar edilen ve kritik puanlı güvenlik açıkları. Haber '
                            'bildirimlerinden ayrıdır.',
                            style: muted,
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: t.rem(0.5)),
                    TpToggle(
                      value: prefs.securityAlerts,
                      onChanged: (v) => ref.read(notificationPrefsProvider.notifier).setSecurityAlerts(v),
                    ),
                  ],
                ),
                SizedBox(height: t.rem(0.625)),
                Text('Haberler', style: t.text(t.rem(0.75), weight: FontWeight.w600)),
              ],
              SizedBox(height: t.rem(0.375)),
              levels(area),
            ],
          ),
        ),
      Text(
        'Tümü: alandaki her yeni haber ve yazı. Önemli: büyük ürün ve model lansmanları, geniş kitleyi '
        'ilgilendiren gelişmeler (günde birkaç bildirim). Kapalı: bu alandan haber bildirimi gelmez.',
        style: muted,
      ),
    ]);
  }
}
