import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frecu/app/intro/intro_curve.dart';
import 'package:frecu/app/theme/app_theme.dart';
import 'package:frecu/core/design/fr_theme.dart';
import 'package:frecu/core/design/motion/reduced_motion.dart';
import 'package:frecu/core/design/tokens/fr_type.dart';
import 'package:frecu/features/settings/presentation/providers/app_version_provider.dart';
import 'package:frecu/i18n/strings.g.dart';

export 'package:frecu/app/intro/intro_curve.dart' show IntroCurve;

/// Intro de Frecu al arrancar (`V.splash` y `drawSplash` del prototipo): la
/// portadora plana crece, se modula y se pliega en la marca de Frecu; luego
/// aparecen «frecu», «Voz de grupo. Sin internet.» y el pie «v0.1.0 · Red
/// local · Malla P2P».
///
/// Va siempre en noche, como el splash nativo que la precede. Cubre la app
/// mientras se abre la primera ruta debajo y, a los [duration] o con un
/// toque, se funde y deja ver esa ruta. Con movimiento reducido queda quieta
/// en su último cuadro durante [reducedDuration].
class FrecuIntroGate extends StatefulWidget {
  /// Muestra la intro sobre [child] (el navegador de la app).
  const FrecuIntroGate({required this.child, super.key});

  /// La app que la intro deja ver al terminar.
  final Widget child;

  /// Lo que dura la intro antes de fundirse (`after('splash')`: 3,9 s).
  static const Duration duration = Duration(milliseconds: 3900);

  /// Lo que se queda quieta con movimiento reducido.
  static const Duration reducedDuration = Duration(milliseconds: 1500);

  /// Fundido a la primera ruta (`fade` del prototipo).
  static const Duration exitDuration = Duration(milliseconds: 620);

  /// Fundido con movimiento reducido.
  static const Duration reducedExitDuration = Duration(milliseconds: 280);

  @override
  State<FrecuIntroGate> createState() => _FrecuIntroGateState();
}

class _FrecuIntroGateState extends State<FrecuIntroGate>
    with TickerProviderStateMixin {
  /// Tiempo de la intro, de 0 a [FrecuIntroGate.duration].
  late final AnimationController _play = AnimationController(
    vsync: this,
    // Dura lo mismo aunque el sistema acorte las animaciones.
    animationBehavior: AnimationBehavior.preserve,
  )..addStatusListener(_onPlayStatus);

  /// Fundido de salida, de 0 a 1.
  late final AnimationController _exit = AnimationController(
    vsync: this,
    animationBehavior: AnimationBehavior.preserve,
  )..addStatusListener(_onExitStatus);

  bool _started = false;
  bool _reduce = false;
  bool _done = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _reduce = context.reduceMotion;
    _play
      ..duration = _reduce
          ? FrecuIntroGate.reducedDuration
          : FrecuIntroGate.duration
      ..forward();
    _exit.duration = _reduce
        ? FrecuIntroGate.reducedExitDuration
        : FrecuIntroGate.exitDuration;
  }

  void _onPlayStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) _leave();
  }

  void _onExitStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && mounted) {
      setState(() => _done = true);
    }
  }

  /// Empieza a fundirse; un toque la adelanta.
  void _leave() {
    if (_exit.isAnimating || _exit.isCompleted) return;
    _play.stop();
    _exit.forward();
  }

  @override
  void dispose() {
    _play.dispose();
    _exit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // La app es siempre el primer hijo, con los mismos envoltorios: así no se
    // vuelve a montar al terminar la intro.
    return Stack(
      fit: StackFit.expand,
      children: [
        // Barra de estado legible con el tema de la app al quitarse la intro,
        // que la deja clara.
        AnnotatedRegion<SystemUiOverlayStyle>(
          value: Theme.of(context).brightness == Brightness.dark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark,
          child: AnimatedBuilder(
            animation: _exit,
            child: widget.child,
            builder: (context, child) => _entering(context, child!),
          ),
        ),
        if (!_done)
          AnimatedBuilder(
            animation: _exit,
            builder: (context, child) {
              final out = Interval(
                0,
                420 / 620,
                curve: context.fr.motion.easeOut,
              ).transform(_exit.value);
              return IgnorePointer(
                ignoring: _exit.isAnimating,
                child: Opacity(opacity: 1 - out, child: child),
              );
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _leave,
              child: Semantics(
                button: true,
                onTapHint: t.splash.skip,
                child: FrecuIntro(
                  seconds: _play.drive(
                    Tween<double>(
                      begin: 0,
                      end: FrecuIntroGate.duration.inMicroseconds / 1e6,
                    ),
                  ),
                  still: _reduce,
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// La primera ruta entra con el fundido de Portadora: escala 1,03 y
  /// desenfoque de 6 px que se van; con movimiento reducido, solo opacidad.
  Widget _entering(BuildContext context, Widget child) {
    final t = _done ? 1.0 : context.fr.motion.easeOut.transform(_exit.value);
    final blur = _reduce ? 0.0 : 6 * (1 - t);
    return Opacity(
      opacity: t,
      child: ImageFiltered(
        enabled: blur > 0,
        imageFilter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Transform.scale(
          scale: _reduce ? 1 : 1.03 - 0.03 * t,
          child: child,
        ),
      ),
    );
  }
}

/// Pantalla de la intro en el instante [seconds] (o quieta en su último
/// cuadro si [still]), siempre con los colores de noche.
class FrecuIntro extends ConsumerWidget {
  /// Crea la intro.
  const FrecuIntro({required this.seconds, this.still = false, super.key});

  /// Segundos desde que empezó.
  final Animation<double> seconds;

  /// Quieta en el cuadro final (movimiento reducido).
  final bool still;

  /// Segundo del cuadro final: la firma ya se plegó y se asentó.
  static const double stillAt = 3.2;

  static final ThemeData _night = AppTheme.dark;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final version = ref.watch(appVersionProvider).value;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Theme(
        data: _night,
        child: Builder(
          builder: (context) {
            final fr = context.fr;
            return ColoredBox(
              color: fr.colors.bg0,
              // La intro va encima del navegador, fuera de todo `Material`:
              // sin este estilo, sus textos heredan el de error de
              // `MaterialApp`, con subrayado doble amarillo.
              // Se construye una vez: la portadora se repinta con [seconds] y
              // la marca y el pie cambian solo en sus tramos.
              child: DefaultTextStyle(
                style: fr.type.body.copyWith(color: fr.colors.tx1),
                child: LayoutBuilder(
                  builder: (context, constraints) =>
                      _frame(fr, constraints.biggest, version),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _frame(FrTheme fr, Size size, String? version) {
    final c = fr.colors;
    final center = IntroCurve.centerOf(size);
    final time = still
        ? const AlwaysStoppedAnimation<double>(stillAt)
        : seconds;
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: CustomPaint(
            key: const Key('frecu_intro_carrier'),
            painter: IntroPainter(
              seconds: time,
              ink: c.signalFg,
              glow: c.glowOf(c.signalFg),
              ticks: c.ink,
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: center.dy + 132,
          child: _Mark(
            progress: still
                ? kAlwaysCompleteAnimation
                : time.drive(_Keyframe(2.08, 2.704, fr.motion.easeOut)),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 44,
          child: FadeTransition(
            opacity: still
                ? kAlwaysCompleteAnimation
                : time.drive(const _Keyframe(2.6, 3.12, Curves.ease)),
            child: _Foot(version: version, style: fr.type.labelS, color: c.tx3),
          ),
        ),
      ],
    );
  }
}

/// Avance de 0 a 1 entre [from] y [to] segundos, con [curve].
class _Keyframe extends Animatable<double> {
  const _Keyframe(this.from, this.to, this.curve);

  final double from;
  final double to;
  final Curve curve;

  @override
  double transform(double t) =>
      curve.transform(((t - from) / (to - from)).clamp(0.0, 1.0));
}

/// «frecu» y «Voz de grupo. Sin internet.», que suben 14 px y se enfocan
/// con [progress]; solo se reconstruye cuando ese avance cambia.
class _Mark extends StatefulWidget {
  const _Mark({required this.progress});

  final Animation<double> progress;

  @override
  State<_Mark> createState() => _MarkState();
}

class _MarkState extends State<_Mark> {
  late double _progress = widget.progress.value;

  @override
  void initState() {
    super.initState();
    widget.progress.addListener(_onTick);
  }

  @override
  void didUpdateWidget(_Mark oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.progress == widget.progress) return;
    oldWidget.progress.removeListener(_onTick);
    widget.progress.addListener(_onTick);
    _progress = widget.progress.value;
  }

  @override
  void dispose() {
    widget.progress.removeListener(_onTick);
    super.dispose();
  }

  void _onTick() {
    final progress = widget.progress.value;
    if (progress != _progress) setState(() => _progress = progress);
  }

  @override
  Widget build(BuildContext context) {
    final fr = context.fr;
    final progress = _progress;
    final blur = 8 * (1 - progress);
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          t.splash.title,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: FrFonts.ui,
            fontSize: 46,
            height: 1,
            letterSpacing: -1.84,
            fontWeight: const FontWeight(790),
            fontVariations: const [
              FontVariation.weight(790),
              FontVariation.width(125),
            ],
            color: fr.colors.tx1,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          t.splash.tagline,
          textAlign: TextAlign.center,
          style: fr.type.body.copyWith(height: 1, color: fr.colors.tx2),
        ),
      ],
    );
    return Opacity(
      opacity: progress,
      child: Transform.translate(
        offset: Offset(0, 14 * (1 - progress)),
        child: blur > 0.01
            ? ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
                child: content,
              )
            : content,
      ),
    );
  }
}

/// Pie: versión, «Red local» y «Malla P2P» separados por puntos.
class _Foot extends StatelessWidget {
  const _Foot({
    required this.version,
    required this.style,
    required this.color,
  });

  final String? version;
  final TextStyle style;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final version = this.version;
    final items = [
      if (version != null) t.splash.version(version: version),
      t.splash.localNetwork,
      t.splash.mesh,
    ];
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 18,
      children: [
        for (final (i, item) in items.indexed) ...[
          if (i > 0) Text('·', style: style.copyWith(color: color)),
          Text(item.toUpperCase(), style: style.copyWith(color: color)),
        ],
      ],
    );
  }
}
