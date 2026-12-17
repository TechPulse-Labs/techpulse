import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/areas.dart';
import '../core/theme.dart';
import '../state/custom_areas.dart';
import '../state/providers.dart';
import 'topic_picker.dart';
import 'widgets/common.dart';
import 'widgets/sheet.dart';
import 'widgets/tp_glyphs.dart';
import 'widgets/tp_icon.dart';

/// İlk açılış: tanıtım ekranı ("Anladım") ve ardından tercih ekranı (alanlar, isim, orijinal başlık, yazı boyutu,
/// tema). Hakkında'dan yeniden açılabilir; o zaman tercihler mevcut değerlerle gelir.
class OnboardingFlow extends StatefulWidget {
  const OnboardingFlow({super.key, this.onSaved});

  /// Tercihler kaydedilince (ör. bildirim listesini seçilen alanlara göre başlatmak için).
  final VoidCallback? onSaved;

  @override
  State<OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends State<OnboardingFlow> {
  bool _preferences = false;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: _preferences
          ? PreferencesScreen(key: const ValueKey('tercihler'), onSaved: widget.onSaved)
          : OnboardingScreen(key: const ValueKey('tanitim'), onDone: () => setState(() => _preferences = true)),
    );
  }
}

/// Tanıtım ekranı: uygulamanın ne sunduğu; "Anladım" ile tercih ekranına geçilir.
class OnboardingScreen extends ConsumerWidget {
  const OnboardingScreen({super.key, required this.onDone});

  final VoidCallback onDone;

  static const _features = [
    ('Temel ve Teknik Okuma Modu', 'Her haberi tek dokunuşla sade özet veya derin mühendislik analizi olarak okuyun.'),
    (
      'Alan Seçimi, Alt Başlıklar ve Filtreleme',
      'İlgilendiğiniz teknoloji alanlarını seçin; içerikleri alan, zaman ve sıralamaya göre filtreleyin.',
    ),
    (
      'Haftalık Gelişmeler, Popüler Gündem ve Bildirimler',
      'Seçtiğiniz alanlara özel haftalık özetleri, gündemdeki popüler konuları ve anlık gelişmeleri takip edin.',
    ),
    (
      'Satır Arası Not ve Kişisel Arşiv',
      'Okurken paragrafların yanına çalışma notlarınızı ekleyin, makaleleri kaydedip notlarınızda arayın.',
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tp;
    final small = t.text(11, color: t.c.textMuted, height: 1.625);
    return Material(
      color: t.c.bgApp,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: EdgeInsets.symmetric(horizontal: t.rem(1.5), vertical: t.rem(1.75)),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight - t.rem(3.5)),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: EdgeInsets.only(top: t.rem(0.25)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Center(child: PulseMark(hero: true)),
                        SizedBox(height: t.rem(0.75)),
                        Center(child: Wordmark(size: 24, techColor: t.c.tech)),
                        SizedBox(height: t.rem(0.25)),
                        Text(
                          'Teknoloji Dünyasının Nabzı Burada',
                          textAlign: TextAlign.center,
                          style: t.text(12.5, weight: FontWeight.w500, color: t.c.textMuted, tracking: Tp.tight),
                        ),
                        SizedBox(height: t.rem(0.25) + t.rem(0.25)),
                        Text(
                          'Yapay zekadan siber güvenliğe, yazılımdan donanıma kadar önemli gelişmeleri küresel kaynaklardan derleyip sade Türkçe özetlerle cebinize getiriyoruz.',
                          textAlign: TextAlign.center,
                          style: small,
                        ),
                        SizedBox(height: t.rem(1)),
                        // Gizlilik ve cihaz içi saklama
                        Container(
                          padding: EdgeInsets.all(t.rem(0.75)),
                          decoration: BoxDecoration(
                            color: t.c.accentSoft,
                            borderRadius: BorderRadius.circular(t.rem(1)),
                            border: Border.all(color: t.c.accent),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  TpIcon(TpGlyphs.lock, size: 14, color: t.c.accent, strokeWidth: 2.2),
                                  SizedBox(width: t.rem(0.5)),
                                  Expanded(
                                    child: Text(
                                      'Hesap yok, bulut takibi yok. Her şey cihazınızda.',
                                      style: t.text(
                                        t.rem(0.75),
                                        weight: FontWeight.w700,
                                        color: t.c.accent,
                                        height: 1 / 0.75,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: t.rem(0.25)),
                              Text(
                                'Kişisel verilerinizi sunucularımızda saklamıyoruz. Seçtiğiniz alanlar, kaydettiğiniz makaleler ve aldığınız tüm notlar yalnızca telefonunuzda kalır.',
                                style: small,
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: t.rem(1)),
                        // Telefon bildirimleri hatırlatması
                        Container(
                          padding: EdgeInsets.all(t.rem(0.75)),
                          decoration: BoxDecoration(
                            color: t.c.bgCard,
                            borderRadius: BorderRadius.circular(t.rem(1)),
                            border: Border.all(color: t.c.border),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: EdgeInsets.only(top: t.rem(0.125)),
                                child: TpIcon(TpGlyphs.bell, size: t.rem(1), color: t.c.accent),
                              ),
                              SizedBox(width: t.rem(0.625)),
                              Expanded(
                                child: Text.rich(
                                  TextSpan(
                                    style: small,
                                    children: [
                                      const TextSpan(
                                        text: 'Seçtiğiniz alanlardaki önemli haberler, uygulama kapalıyken de ',
                                      ),
                                      TextSpan(
                                        text: 'telefonunuza bildirim olarak',
                                        style: small.copyWith(fontWeight: FontWeight.w700),
                                      ),
                                      const TextSpan(
                                        text:
                                            ' gelir. Bunun için tercihlerinizi kaydedince sorulan bildirim iznine “İzin ver” deyin. Hangi haberlerin geleceğini (tümü, yalnızca önemliler ya da kritik açık uyarıları) Ayarlar’daki “Bildirimler” satırından seçebilirsiniz.',
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: t.rem(1)),
                        for (var i = 0; i < _features.length; i++) ...[
                          if (i > 0) SizedBox(height: t.rem(0.5)),
                          _Feature(number: i + 1, title: _features[i].$1, desc: _features[i].$2),
                        ],
                      ],
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.only(top: t.rem(1)),
                    child: PrimaryButton(label: 'Anladım', shadow: true, onTap: onDone),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Feature extends StatelessWidget {
  const _Feature({required this.number, required this.title, required this.desc});

  final int number;
  final String title;
  final String desc;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    return Container(
      padding: EdgeInsets.all(t.rem(0.625)),
      decoration: BoxDecoration(
        color: t.c.bgCard,
        borderRadius: BorderRadius.circular(t.rem(0.75)),
        border: Border.all(color: t.c.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: EdgeInsets.only(top: t.rem(0.125)),
            width: t.rem(1.25),
            height: t.rem(1.25),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: t.c.accent, borderRadius: BorderRadius.circular(t.rem(0.375))),
            child: Text(
              '$number',
              style: t.mono(10, weight: FontWeight.w700, color: t.c.accentContrast, height: 1),
            ),
          ),
          SizedBox(width: t.rem(0.625)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: t.text(t.rem(0.75), weight: FontWeight.w600, height: 1 / 0.75),
                ),
                Text(
                  desc,
                  style: t.text(11, color: t.c.textMuted, height: t.rem(1) / 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Tercih ekranı: ilgilenilen alanlar (en az bir tane), isteğe bağlı isim, orijinal başlıkların gösterilmesi, yazı
/// boyutu ve tema. Yazı boyutu ve tema seçildiği anda önizlenir; hepsi "Kaydet ve Başla" ile kaydedilir.
class PreferencesScreen extends ConsumerStatefulWidget {
  const PreferencesScreen({super.key, this.onSaved});

  final VoidCallback? onSaved;

  @override
  ConsumerState<PreferencesScreen> createState() => _PreferencesScreenState();
}

class _PreferencesScreenState extends ConsumerState<PreferencesScreen> {
  late final Settings _initial = ref.read(settingsProvider);
  late final bool _firstRun = !ref.read(sharedPreferencesProvider).containsKey(PrefKeys.interests);

  /// İlk açılışta seçim kullanıcıya bırakılır; tanıtım yeniden açıldıysa mevcut alanlar seçili gelir.
  late final Set<Area> _areas = _firstRun ? <Area>{} : {..._initial.interests};

  /// Kendi alanları ("Node.js" gibi); "Kaydet ve Başla" ile kaydedilir.
  late final List<CustomArea> _custom = [...ref.read(customAreasProvider)];
  late final TextEditingController _name = TextEditingController(text: _initial.name);
  final _nameFocus = FocusNode();
  late bool _original = _initial.showOriginalTitle;
  bool _tried = false;

  @override
  void dispose() {
    _name.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  Future<void> _addTopics() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final result = await showTopicPicker(context, selected: _custom, areas: _areas);
    if (result == null || !mounted) return;
    setState(() {
      _custom
        ..clear()
        ..addAll(result);
    });
  }

  void _save() {
    if (_areas.isEmpty && _custom.isEmpty) {
      setState(() => _tried = true);
      return;
    }
    ref.read(customAreasProvider.notifier).set(_custom);
    final settings = ref.read(settingsProvider);
    ref
        .read(settingsProvider.notifier)
        .savePreferences(
          interests: _areas,
          name: _name.text,
          showOriginalTitle: _original,
          font: settings.font,
          themeMode: settings.themeMode,
        );
    FocusManager.instance.primaryFocus?.unfocus();
    widget.onSaved?.call();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final settings = ref.watch(settingsProvider);
    final small = t.text(11, color: t.c.textMuted, height: 1.6);
    Widget section(String title, String caption, Widget child) => Container(
      padding: EdgeInsets.all(t.rem(0.875)),
      decoration: BoxDecoration(
        color: t.c.bgCard,
        borderRadius: BorderRadius.circular(t.rem(1)),
        border: Border.all(color: t.c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: t.text(t.rem(0.8125), weight: FontWeight.w700, height: 1.35)),
          SizedBox(height: t.rem(0.125)),
          Text(caption, style: small),
          SizedBox(height: t.rem(0.625)),
          child,
        ],
      ),
    );
    final gap = SizedBox(height: t.rem(0.75));
    return Material(
      color: t.c.bgApp,
      child: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(t.rem(1.5), t.rem(1.5), t.rem(1.5), t.rem(1)),
                children: [
                  const Center(child: PulseMark()),
                  SizedBox(height: t.rem(0.75)),
                  Text(
                    'Tercihlerinizi Belirleyin',
                    textAlign: TextAlign.center,
                    style: t.text(t.rem(1.125), weight: FontWeight.w700, tracking: Tp.tight, height: 1.4),
                  ),
                  SizedBox(height: t.rem(0.25)),
                  Text(
                    'Akışınız ve bildirimleriniz bu seçimlere göre hazırlanır. Hepsini sonradan Ayarlar’dan değiştirebilirsiniz.',
                    textAlign: TextAlign.center,
                    style: small,
                  ),
                  SizedBox(height: t.rem(1.25)),
                  section(
                    'İlgilendiğiniz alanlar',
                    'En az bir alan seçin ya da kendi alanınızı ekleyin (ör. Node.js). “Sizin İçin” akışı ve bildirimler bu alanlardan gelir.',
                    Wrap(
                      spacing: t.rem(0.375),
                      runSpacing: t.rem(0.375),
                      children: [
                        for (final area in Area.topicOrder)
                          ChoiceButton(
                            label: area.label,
                            selected: _areas.contains(area),
                            selectedBorder: true,
                            onTap: () => setState(() => _areas.contains(area) ? _areas.remove(area) : _areas.add(area)),
                          ),
                        for (final custom in _custom)
                          CustomAreaChip(
                            label: custom.label,
                            onRemove: () => setState(() => _custom.removeWhere((c) => c.id == custom.id)),
                          ),
                        AddTopicChip(onTap: _addTopics),
                      ],
                    ),
                  ),
                  if (_tried && _areas.isEmpty && _custom.isEmpty) ...[
                    SizedBox(height: t.rem(0.375)),
                    Text(
                      'Devam etmek için en az bir alan seçin ya da kendi alanınızı ekleyin.',
                      style: t.text(11, weight: FontWeight.w600, color: t.c.red600),
                    ),
                  ],
                  gap,
                  section(
                    'İsminiz (isteğe bağlı)',
                    'Ana sayfadaki selamlamada kullanılır; yalnızca bu cihazda saklanır.',
                    Container(
                      decoration: BoxDecoration(
                        color: t.c.bgSubtle,
                        borderRadius: BorderRadius.circular(t.rem(0.75)),
                        border: Border.all(color: t.c.border),
                      ),
                      child: TextField(
                        controller: _name,
                        focusNode: _nameFocus,
                        maxLength: 42,
                        textCapitalization: TextCapitalization.words,
                        style: t.text(t.rem(0.8125)),
                        cursorColor: t.c.accent,
                        decoration: InputDecoration(
                          isDense: true,
                          counterText: '',
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.all(t.rem(0.75)),
                          hintText: 'Örneğin: Adem',
                          hintStyle: t.text(t.rem(0.8125), color: t.c.textMuted),
                          suffixIcon: ClearTextButton(controller: _name, focusNode: _nameFocus),
                          suffixIconConstraints: const BoxConstraints(),
                        ),
                      ),
                    ),
                  ),
                  gap,
                  section(
                    'Orijinal başlıklar',
                    'Haber sayfasında Türkçe başlığın altında kaynağın İngilizce başlığı da gösterilsin mi?',
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _original ? 'Gösterilecek' : 'Gösterilmeyecek',
                            style: t.text(t.rem(0.75), weight: FontWeight.w600),
                          ),
                        ),
                        TpToggle(value: _original, onChanged: (v) => setState(() => _original = v)),
                      ],
                    ),
                  ),
                  gap,
                  section(
                    'Yazı boyutu',
                    'Seçtiğiniz boyut bu ekrana hemen uygulanır.',
                    Row(
                      children: [
                        for (final f in FontScale.values) ...[
                          if (f != FontScale.small) SizedBox(width: t.rem(0.375)),
                          Expanded(
                            child: ChoiceButton(
                              label: f.label,
                              selected: settings.font == f,
                              expand: true,
                              onTap: () => ref.read(settingsProvider.notifier).setFont(f),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  gap,
                  section(
                    'Görünüm',
                    'Sistem, telefonunuzun açık veya koyu tema ayarını izler.',
                    Row(
                      children: [
                        for (final (mode, label) in const [
                          (ThemeMode.system, 'Sistem'),
                          (ThemeMode.light, 'Aydınlık'),
                          (ThemeMode.dark, 'Karanlık'),
                        ]) ...[
                          if (mode != ThemeMode.system) SizedBox(width: t.rem(0.375)),
                          Expanded(
                            child: ChoiceButton(
                              label: label,
                              selected: settings.themeMode == mode,
                              expand: true,
                              onTap: () => ref.read(settingsProvider.notifier).setTheme(mode),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(t.rem(1.5), t.rem(0.5), t.rem(1.5), t.rem(1)),
              child: PrimaryButton(label: 'Kaydet ve Başla', shadow: true, onTap: _save),
            ),
          ],
        ),
      ),
    );
  }
}
