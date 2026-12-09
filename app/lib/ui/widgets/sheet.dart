import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../state/providers.dart';
import 'common.dart';

/// Alttan açılan pencere: arkası `bg-black/50 backdrop-blur-[2px]`, kendisi `rounded-t-3xl border-t p-5`.
/// Güncel uygulamalardaki gibi pencerenin dışındaki boş alana dokununca da kapanır (Kapat düğmesi ve geri tuşu da
/// kapatır).
///
/// [expandable] true verilirse pencere [maxHeightFactor] yüksekliğinde açılır, yukarı çekilince durum çubuğunun
/// altına kadar tam sayfa olur, aşağı çekilince kapanır ([DraggableScrollableSheet]). Bu durumda pencere içeriği
/// kaydırmaz ve iç boşluk vermez: [builder] tüm yüksekliği doldurmalı, kaydırılan listesi `primary: true` ile
/// pencerenin kaydırma denetleyicisine bağlanmalı (liste yukarı çekilince önce pencere büyür, sonra liste kayar).
/// Sabit başlık [SheetDragArea] ile sarılırsa başlıktan da çekilebilir.
Future<T?> showTpSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool dismissible = true,
  double? maxHeightFactor,
  EdgeInsets? padding,
  bool shadow = false,
  bool expandable = false,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.transparent,
    barrierLabel: 'Kapat',
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (context, animation, secondary) {
      return _SheetFrame(
        dismissible: dismissible,
        maxHeightFactor: maxHeightFactor,
        padding: padding,
        shadow: shadow,
        expandable: expandable,
        animation: animation,
        child: Builder(builder: builder),
      );
    },
  );
}

class _SheetFrame extends StatelessWidget {
  const _SheetFrame({
    required this.child,
    required this.dismissible,
    required this.maxHeightFactor,
    required this.padding,
    required this.shadow,
    required this.animation,
    this.expandable = false,
  });

  final Widget child;
  final bool dismissible;
  final double? maxHeightFactor;
  final EdgeInsets? padding;
  final bool shadow;
  final bool expandable;
  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    final media = MediaQuery.of(context);
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
    final maxHeight = media.size.height * (maxHeightFactor ?? 0.92);
    final decoration = BoxDecoration(
      color: t.c.bgCard,
      borderRadius: BorderRadius.vertical(top: Radius.circular(t.rem(1.5))),
      border: Border(top: BorderSide(color: t.c.border)),
      boxShadow: shadow ? const [BoxShadow(color: Color(0x40000000), blurRadius: 50, offset: Offset(0, 25))] : null,
    );
    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          Positioned.fill(
            child: FadeTransition(
              opacity: curved,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: dismissible ? () => Navigator.of(context).maybePop() : null,
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 2, sigmaY: 2),
                  child: const ColoredBox(color: Color(0x80000000)),
                ),
              ),
            ),
          ),
          if (expandable)
            // Tam sayfa olabilen pencere: durum çubuğunun (ve açıksa klavyenin) dışında kalan alanı kullanır.
            Positioned.fill(
              child: Padding(
                padding: EdgeInsets.only(top: media.padding.top, bottom: media.viewInsets.bottom),
                child: SlideTransition(
                  position: Tween(begin: const Offset(0, 0.12), end: Offset.zero).animate(curved),
                  child: FadeTransition(
                    opacity: curved,
                    child: LayoutBuilder(
                      builder: (context, constraints) => _ExpandableSheet(
                        // Açılış yüksekliği ekran yüksekliğine göre verilir; kullanılabilir alana oranlanır.
                        initialSize: constraints.maxHeight <= 0
                            ? 1.0
                            : (maxHeight / constraints.maxHeight).clamp(_ExpandableSheet.minSize + 0.05, 1.0),
                        dismissible: dismissible,
                        decoration: decoration,
                        child: child,
                      ),
                    ),
                  ),
                ),
              ),
            )
          else
            Align(
              alignment: Alignment.bottomCenter,
              child: SlideTransition(
                position: Tween(begin: const Offset(0, 0.12), end: Offset.zero).animate(curved),
                child: FadeTransition(
                  opacity: curved,
                  child: Padding(
                    padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: maxHeight - media.viewInsets.bottom, maxWidth: 640),
                      child: Container(
                        width: double.infinity,
                        decoration: decoration,
                        child: SingleChildScrollView(
                          padding: (padding ?? EdgeInsets.all(t.rem(1.25))).add(
                            EdgeInsets.only(bottom: media.viewInsets.bottom > 0 ? 0 : media.padding.bottom),
                          ),
                          child: child,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Testlerde ve ölçümde pencerenin kendisini (yüzeyini) bulmak için anahtar.
const tpSheetSurfaceKey = ValueKey<String>('tpSheetSurface');

/// Yukarı çekilince tam sayfa olan, aşağı çekilince kapanan pencere gövdesi (bkz. [showTpSheet] `expandable`).
class _ExpandableSheet extends StatefulWidget {
  const _ExpandableSheet({
    required this.initialSize,
    required this.dismissible,
    required this.decoration,
    required this.child,
  });

  /// Bu yüksekliğe (kullanılabilir alanın oranı) inilince pencere kapanır.
  static const minSize = 0.25;

  final double initialSize;
  final bool dismissible;
  final Decoration decoration;
  final Widget child;

  @override
  State<_ExpandableSheet> createState() => _ExpandableSheetState();
}

class _ExpandableSheetState extends State<_ExpandableSheet> {
  final _controller = DraggableScrollableController();
  bool _closing = false;

  /// Kapatılamayan pencere açılış yüksekliğinin altına inmez.
  double get _min => widget.dismissible ? _ExpandableSheet.minSize : widget.initialSize;

  /// Bırakınca oturulan yükseklikler: en alt (kapanır), açılış yüksekliği, tam sayfa.
  List<double> get _stops => ({_min, widget.initialSize, 1.0}.toList()..sort());

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onSize);
  }

  @override
  void dispose() {
    _controller.removeListener(_onSize);
    _controller.dispose();
    super.dispose();
  }

  void _onSize() {
    if (_closing || !widget.dismissible || !_controller.isAttached) return;
    if (_controller.size <= _min + 0.01) {
      _closing = true;
      // Çizim sırasında değil, o anki iş bitince kapatılır.
      scheduleMicrotask(() {
        if (mounted) unawaited(Navigator.of(context).maybePop());
      });
    }
  }

  /// Sabit başlıktan sürükleme: pencere parmakla birlikte büyür ya da küçülür.
  void _drag(DragUpdateDetails details) {
    if (!_controller.isAttached) return;
    final delta = _controller.pixelsToSize(details.primaryDelta ?? details.delta.dy);
    _controller.jumpTo((_controller.size - delta).clamp(_min, 1.0));
  }

  /// Bırakınca hıza göre bir sonraki, yavaşsa en yakın yüksekliğe oturur.
  void _release(DragEndDetails details) {
    if (!_controller.isAttached) return;
    final size = _controller.size;
    final velocity = details.primaryVelocity ?? 0.0;
    final stops = _stops;
    double target;
    if (velocity < -400) {
      target = stops.firstWhere((s) => s > size + 0.001, orElse: () => stops.last);
    } else if (velocity > 400) {
      target = stops.lastWhere((s) => s < size - 0.001, orElse: () => stops.first);
    } else {
      target = stops.reduce((a, b) => (a - size).abs() <= (b - size).abs() ? a : b);
    }
    unawaited(_controller.animateTo(target, duration: const Duration(milliseconds: 220), curve: Curves.easeOutCubic));
  }

  @override
  Widget build(BuildContext context) {
    final initial = widget.initialSize;
    return _SheetDragScope(
      state: this,
      child: DraggableScrollableSheet(
        controller: _controller,
        initialChildSize: initial,
        minChildSize: _min,
        maxChildSize: 1,
        snap: true,
        snapSizes: initial > _min && initial < 1 ? [initial] : null,
        builder: (context, scrollController) => Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: SizedBox.expand(
              child: DecoratedBox(
                key: tpSheetSurfaceKey,
                decoration: widget.decoration,
                child: PrimaryScrollController(
                  controller: scrollController,
                  // Üst boşluğu (durum çubuğu) pencerenin kendisi bırakıyor; içerikte tekrar eklenmesin.
                  child: MediaQuery.removePadding(context: context, removeTop: true, child: widget.child),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SheetDragScope extends InheritedWidget {
  const _SheetDragScope({required this.state, required super.child});

  final _ExpandableSheetState state;

  @override
  bool updateShouldNotify(_SheetDragScope oldWidget) => state != oldWidget.state;
}

/// Büyüyebilen pencerede ([showTpSheet] `expandable`) sabit başlığı sürüklenebilir yapar; diğer pencerelerde
/// içeriği olduğu gibi gösterir.
class SheetDragArea extends StatelessWidget {
  const SheetDragArea({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_SheetDragScope>();
    if (scope == null) return child;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragUpdate: scope.state._drag,
      onVerticalDragEnd: scope.state._release,
      child: child,
    );
  }
}

/// Pencere başlığı: solda başlık (ve alt yazı), sağda yazı düğmeleri ("Sıfırla", "Kapat").
class SheetHeader extends StatelessWidget {
  const SheetHeader({super.key, required this.title, this.subtitle, this.subtitleSize = 11, this.actions = const []});

  final String title;
  final String? subtitle;
  final double subtitleSize;
  final List<SheetAction> actions;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: t.text(t.rem(1), weight: FontWeight.w700, height: 1.5)),
              if (subtitle != null) Text(subtitle!, style: t.text(subtitleSize, color: t.c.textMuted, height: 1.5)),
            ],
          ),
        ),
        for (var i = 0; i < actions.length; i++) ...[
          if (i > 0) SizedBox(width: t.rem(0.75)),
          Press(
            onTap: actions[i].onTap,
            child: Text(
              actions[i].label,
              textAlign: TextAlign.right,
              style: t.mono(actions[i].size ?? t.rem(0.75), color: actions[i].color ?? t.c.textMuted, height: 1 / 0.75),
            ),
          ),
        ],
      ],
    );
  }
}

class SheetAction {
  const SheetAction(this.label, this.onTap, {this.color, this.size});

  final String label;
  final VoidCallback onTap;
  final Color? color;
  final double? size;
}

/// Tam genişlikte vurgu düğmesi ("Uygula", "Notu Kaydet", "Başla").
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onTap,
    this.verticalPadding,
    this.weight = FontWeight.w700,
    this.color,
    this.textColor,
    this.shadow = false,
  });

  final String label;
  final VoidCallback onTap;
  final double? verticalPadding;
  final FontWeight weight;
  final Color? color;
  final Color? textColor;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final t = context.tp;
    return Press(
      onTap: onTap,
      pressedOpacity: 0.9,
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(vertical: verticalPadding ?? t.rem(0.75)),
        decoration: BoxDecoration(
          color: color ?? t.c.accent,
          borderRadius: BorderRadius.circular(t.rem(0.75)),
          boxShadow: shadow ? const [BoxShadow(color: Color(0x0D000000), blurRadius: 2, offset: Offset(0, 1))] : null,
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: t.text(t.rem(0.75), weight: weight, color: textColor ?? t.c.accentContrast, height: 1 / 0.75),
        ),
      ),
    );
  }
}

/// Ekranın üstünde, durum çubuğunun hemen altında beliren kısa bilgi (2,4 saniye). Alttaki menünün üstünde kolay
/// gözden kaçtığı için yukarıya taşındı; yukarıdan kayarak gelir.
class ToastLayer extends ConsumerStatefulWidget {
  const ToastLayer({super.key});

  @override
  ConsumerState<ToastLayer> createState() => _ToastLayerState();
}

class _ToastLayerState extends ConsumerState<ToastLayer> {
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(toastProvider, (previous, next) {
      _timer?.cancel();
      if (next != null) {
        _timer = Timer(const Duration(milliseconds: 2400), () => ref.read(toastProvider.notifier).hide(next.serial));
      }
    });
    final toast = ref.watch(toastProvider);
    final t = context.tp;
    final top = MediaQuery.paddingOf(context).top + 10;
    return Positioned(
      left: t.rem(1.25),
      right: t.rem(1.25),
      top: top,
      child: IgnorePointer(
        ignoring: toast == null,
        child: Material(
          type: MaterialType.transparency,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween(begin: const Offset(0, -0.6), end: Offset.zero).animate(animation),
                child: child,
              ),
            ),
            child: toast == null
                ? const SizedBox.shrink()
                : Semantics(
                    key: ValueKey(toast.serial),
                    liveRegion: true,
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: t.rem(0.875), vertical: t.rem(0.625)),
                      decoration: BoxDecoration(
                        color: t.c.bgCard,
                        borderRadius: BorderRadius.circular(t.rem(0.75)),
                        border: Border.all(color: t.c.accent),
                        boxShadow: const [
                          BoxShadow(color: Color(0x26000000), blurRadius: 18, offset: Offset(0, 8), spreadRadius: -3),
                          BoxShadow(color: Color(0x1A000000), blurRadius: 6, offset: Offset(0, 3), spreadRadius: -4),
                        ],
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(toast.text, style: t.text(11.5, weight: FontWeight.w500, height: 1.375)),
                          ),
                          SizedBox(width: t.rem(0.5)),
                          Text(
                            '✓',
                            style: t.mono(10, weight: FontWeight.w700, color: t.c.accent),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
