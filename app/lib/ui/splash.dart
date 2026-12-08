import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../core/theme.dart';
import 'widgets/common.dart';

/// Açılış ekranı rengi (Android'in açılış ekranıyla aynı: res/values/splash_colors.xml).
const Color kSplashBackground = Color(0xFF000000);

/// Nabız işaretinin kutusu (dp). Android'in açılış ekranındaki işaretle aynı boyut ve konum: geçiş fark edilmez.
const double kSplashMark = 200;

/// Uygulama açılırken (ve bildirimden ya da paylaşılan bağlantıdan haber açılırken) gösterilen açılış ekranı:
/// ortada büyük logo, altında "TechPulse" yazısı ve küçük harflerle slogan. Uygulama bu sürede verileri yükler.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 650))
    ..forward();

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final text = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.25, 1, curve: Curves.easeOutCubic),
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: kSplashBackground,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Material(
        color: kSplashBackground,
        child: Semantics(
          label: 'TechPulse — Teknoloji Dünyasının Nabzı Burada',
          child: LayoutBuilder(
            builder: (context, constraints) => Stack(
              fit: StackFit.expand,
              children: [
                Center(
                  child: SvgPicture.string(kPulseMarkSvg, width: kSplashMark, height: kSplashMark),
                ),
                Positioned(
                  left: 24,
                  right: 24,
                  top: constraints.maxHeight / 2 + kSplashMark / 2 + 4,
                  child: FadeTransition(
                    opacity: text,
                    child: SlideTransition(
                      position: Tween(begin: const Offset(0, 0.25), end: Offset.zero).animate(text),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text.rich(
                            textAlign: TextAlign.center,
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: 'Tech',
                                  style: t.text(
                                    30,
                                    weight: FontWeight.w700,
                                    color: const Color(0xFFF8F3F0),
                                    height: 1,
                                    tracking: Tp.tight,
                                  ),
                                ),
                                TextSpan(
                                  text: 'Pulse',
                                  style: t.text(
                                    30,
                                    weight: FontWeight.w700,
                                    color: const Color(0xFFD9BFA9),
                                    height: 1,
                                    tracking: Tp.tight,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Teknoloji Dünyasının Nabzı Burada',
                            textAlign: TextAlign.center,
                            style: t.text(12.5, weight: FontWeight.w500, color: const Color(0xB3F2E1D7)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
