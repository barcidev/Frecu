import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/widgets.dart';
import 'package:frecu/core/design/fr_theme.dart';
import 'package:frecu/core/design/motion/fr_spring_curve.dart';
import 'package:frecu/core/design/motion/fr_transition_painters.dart';
import 'package:frecu/core/design/motion/fr_transitions.dart';
import 'package:frecu/core/design/motion/reduced_motion.dart';
import 'package:frecu/core/design/tokens/fr_motion.dart';

/// Efecto de salida de la pantalla que queda abajo.
enum FrUnder {
  /// Bajo la onda: se aleja y se oscurece.
  wave,

  /// Bajo el deslizamiento: se aparta a la izquierda y se oscurece.
  slide,

  /// Bajo el fundido: se desvanece.
  fade,

  /// Bajo una hoja: se aleja, se oscurece y redondea sus esquinas.
  recede,
}

double _progress(Animation<double> animation, Curve curve) =>
    animation.status == AnimationStatus.reverse
    ? curve.flipped.transform(animation.value)
    : curve.transform(animation.value);

const Alignment _viewOrigin = Alignment(0, -0.2);

/// Pantalla que queda abajo con el efecto de salida [kind].
class FrUnderView extends StatelessWidget {
  /// Crea la pantalla de abajo con el efecto [kind] al ritmo de [animation].
  const FrUnderView({
    required this.kind,
    required this.animation,
    required this.child,
    super.key,
  });

  /// Efecto de salida.
  final FrUnder kind;

  /// Animación de la ruta de encima (la secundaria de esta pantalla).
  final Animation<double> animation;

  /// Pantalla de abajo.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final fr = context.fr;
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final e = _effect(fr);
        return CustomPaint(
          foregroundPainter: FrVeilPainter(e.veil),
          child: Transform(
            alignment: _viewOrigin,
            transform: Matrix4.translationValues(0, e.dy, 0)
              ..multiply(Matrix4.diagonal3Values(e.scale, e.scale, 1)),
            child: Opacity(
              opacity: e.opacity,
              child: FractionalTranslation(
                translation: Offset(e.dx, 0),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(e.corner),
                  clipBehavior: e.corner > 0 ? Clip.antiAlias : Clip.none,
                  child: child,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// Escala, desplazamiento, velo, opacidad y radio en el instante actual.
  _Effect _effect(FrTheme fr) {
    final motion = fr.motion;
    final v = animation.value;
    final reversing = animation.status == AnimationStatus.reverse;
    // Al volver, la pantalla de abajo regresa desde el −28 % con el brillo al
    // 0,45, venga de la transición que venga (`back` del prototipo).
    if (reversing && kind != FrUnder.recede) {
      final t = _progress(animation, _backCurve(motion));
      return _Effect(dx: -0.28 * t, veil: 0.55 * t);
    }
    switch (kind) {
      case FrUnder.wave:
        final t = motion.easeOut.transform(v);
        return _Effect(scale: 1 - 0.1 * t, veil: 0.65 * t);
      case FrUnder.slide:
        final t = _progress(animation, _slideCurve(motion));
        return _Effect(dx: -0.28 * t, veil: 0.55 * t);
      case FrUnder.fade:
        final out = Interval(0, 420 / 620, curve: motion.easeOut).transform(v);
        return _Effect(opacity: 1 - out);
      case FrUnder.recede:
        final corner = (fr.radii.sheet + 6) * v;
        return _Effect(
          scale: 1 - 0.07 * v,
          dy: 10 * v,
          veil: 0.45 * v,
          corner: corner,
        );
    }
  }
}

/// Efecto de salida en un instante; sin valores, la pantalla queda igual.
class _Effect {
  const _Effect({
    this.scale = 1,
    this.dx = 0,
    this.dy = 0,
    this.veil = 0,
    this.opacity = 1,
    this.corner = 0,
  });

  final double scale;
  final double dx;
  final double dy;
  final double veil;
  final double opacity;
  final double corner;
}

Curve _slideCurve(FrMotion motion) =>
    FrSpringCurve(motion.springFlow, FrTransitions.slideDuration);

Curve _backCurve(FrMotion motion) =>
    FrSpringCurve(motion.springFlow, FrTransitions.backDuration);

Curve _growCurve(FrMotion motion) =>
    FrSpringCurve(motion.springFlow, const Duration(milliseconds: 620));

/// Pantalla que entra con [transition] y se aparta con su efecto cuando
/// otra entra encima.
class FrTransitionView extends StatefulWidget {
  /// Crea la vista de la transición [transition].
  const FrTransitionView({
    required this.transition,
    required this.animation,
    required this.secondaryAnimation,
    required this.child,
    this.origin,
    this.from,
    super.key,
  });

  /// Transición de entrada.
  final FrTransition transition;

  /// Animación de entrada de la ruta.
  final Animation<double> animation;

  /// Animación de la ruta que entra encima.
  final Animation<double> secondaryAnimation;

  /// Origen global de la onda; por defecto, el último toque.
  final Offset? origin;

  /// Rectángulo global desde el que crece la expansión (la hoja).
  final Rect? from;

  /// Pantalla que entra.
  final Widget child;

  @override
  State<FrTransitionView> createState() => _FrTransitionViewState();
}

class _FrTransitionViewState extends State<FrTransitionView> {
  late final Offset? _origin = widget.origin ?? FrTouchOrigin.last;

  FrUnder? get _under => switch (widget.transition) {
    FrTransition.wave => FrUnder.wave,
    FrTransition.slide => FrUnder.slide,
    FrTransition.fade => FrUnder.fade,
    FrTransition.expand => null,
  };

  @override
  Widget build(BuildContext context) {
    if (context.reduceMotion) {
      return FadeTransition(opacity: widget.animation, child: widget.child);
    }
    final under = _under;
    final entering = AnimatedBuilder(
      animation: widget.animation,
      child: widget.child,
      builder: (context, child) => _enter(context, child!),
    );
    if (under == null) return entering;
    return FrUnderView(
      kind: under,
      animation: widget.secondaryAnimation,
      child: entering,
    );
  }

  Widget _enter(BuildContext context, Widget child) {
    final motion = context.fr.motion;
    final a = widget.animation;
    final back = a.status == AnimationStatus.reverse;
    final dx = back
        ? _backCurve(motion).transform(1 - a.value)
        : widget.transition == FrTransition.slide
        ? 1 - _slideCurve(motion).transform(a.value)
        : 0.0;
    final body = switch (widget.transition) {
      FrTransition.wave => _wave(context, child, back),
      FrTransition.expand => _expand(context, child, back),
      FrTransition.fade => _fade(context, child, back),
      FrTransition.slide => child,
    };
    return FractionalTranslation(translation: Offset(dx, 0), child: body);
  }

  Widget _wave(BuildContext context, Widget child, bool back) {
    final t = back
        ? 1.0
        : context.fr.motion.easeOut.transform(widget.animation.value);
    final scale = 1.08 - 0.08 * t;
    // Entra con brillo 1,5 que baja a 1 (`filter: brightness(1.5)`).
    final brightness =
        FrTransitions.waveBrightness - (FrTransitions.waveBrightness - 1) * t;
    return CustomPaint(
      foregroundPainter: FrRingPainter(
        origin: _origin,
        progress: t,
        color: context.fr.colors.signal,
      ),
      child: ClipPath(
        clipper: FrCircleClipper(_origin, t),
        clipBehavior: t < 1 ? Clip.antiAlias : Clip.none,
        child: CustomPaint(
          foregroundPainter: FrBrightnessPainter(brightness),
          child: Transform.scale(
            scale: scale,
            alignment: _viewOrigin,
            child: child,
          ),
        ),
      ),
    );
  }

  Widget _expand(BuildContext context, Widget child, bool back) {
    final fr = context.fr;
    final a = widget.animation.value;
    const growEnd = 620 / 1100;
    final grow = back
        ? 1.0
        : _growCurve(fr.motion).transform(math.min(1, a / growEnd));
    final surface = back
        ? 0.0
        : 1 - const Interval(growEnd, 1040 / 1100).transform(a);
    final page = back
        ? 1.0
        : Interval(580 / 1100, 1, curve: fr.motion.easeOut).transform(a);
    return LayoutBuilder(
      builder: (context, constraints) {
        final full = Offset.zero & constraints.biggest;
        final from =
            widget.from ??
            Rect.fromLTRB(8, full.height / 2, full.width - 8, full.height - 8);
        return Stack(
          children: [
            Positioned.fromRect(
              rect: Rect.lerp(from, full, grow)!,
              child: Opacity(
                opacity: surface,
                child: FrExpandSurface(grow: grow),
              ),
            ),
            Positioned.fill(
              child: Opacity(
                opacity: page,
                child: Transform.scale(scale: 0.97 + 0.03 * page, child: child),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _fade(BuildContext context, Widget child, bool back) {
    final t = back
        ? 1.0
        : context.fr.motion.easeOut.transform(widget.animation.value);
    // Entra desde un desenfoque de 6 px (`filter: blur(6px)`).
    final blur = FrTransitions.fadeBlur * (1 - t);
    final scaled = Transform.scale(scale: 1.03 - 0.03 * t, child: child);
    return Opacity(
      opacity: t,
      child: blur > 0
          ? ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
              child: scaled,
            )
          : scaled,
    );
  }
}
