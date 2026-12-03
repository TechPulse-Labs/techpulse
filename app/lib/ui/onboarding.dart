import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme.dart';
import '../state/providers.dart';
import 'widgets/common.dart';
import 'widgets/sheet.dart';
import 'widgets/tp_glyphs.dart';
import 'widgets/tp_icon.dart';

/// İlk açılıştaki tanıtım ekranı ("Başla" ile kapanır; Hakkında'dan yeniden açılabilir).
class OnboardingScreen extends ConsumerWidget {
  const OnboardingScreen({super.key});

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
                          'Yapay zekâdan siber güvenliğe, yazılımdan donanıma kadar önemli gelişmeleri küresel kaynaklardan derleyip sade Türkçe özetlerle cebinize getiriyoruz.',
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
                                      const TextSpan(text: 'Güncel gelişmelerden anında haberdar olmak için '),
                                      TextSpan(
                                        text: 'bildirimleri telefonunuzun ayarlarından',
                                        style: small.copyWith(fontWeight: FontWeight.w700),
                                      ),
                                      const TextSpan(text: ' açabilirsiniz.'),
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
                    child: PrimaryButton(
                      label: 'Başla',
                      shadow: true,
                      onTap: () => ref.read(settingsProvider.notifier).finishOnboarding(),
                    ),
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
