import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/widgets.dart';
import 'package:frecu/core/design/fr_theme.dart';
import 'package:frecu/core/design/motion/fr_transitions.dart';
import 'package:frecu/core/design/tokens/fr_colors.dart';

/// Negro puro: bajar el brillo es pintar un velo negro encima.
Color get _black => FrColors.dark.shadow;

/// Centro de la onda: [origin] o, sin toque, abajo al centro (195, 640 de
/// 390 × 844, como el prototipo).
Offset _centerOf(Offset? origin, Size size) =>
    origin ?? Offset(size.width / 2, size.height * 640 / 844);

/// Radio que cubre toda la pantalla desde [center], con 20 px de margen.
double _coverRadius(Offset center, Size size) {
  final dx = math.max(center.dx, size.width - center.dx);
  final dy = math.max(center.dy, size.height - center.dy);
  return math.sqrt(dx * dx + dy * dy) + 20;
}

/// Opacidad a la distancia [r] del centro de un anillo lleno entre los radios
/// [from] y [to] desenfocado con una gaussiana de desviación [sigma]: la
/// convolución en polares, ∫ ρ/σ² · e^(−(r−ρ)²/2σ²) · I0e(rρ/σ²) dρ,
/// integrada por Simpson. Con radios grandes es el perfil de un trazo recto
/// con `erf`; con radios pequeños (al principio de la onda) añade la
/// curvatura.
double _blurredBand(double r, double from, double to, double sigma) {
  const steps = 8;
  final h = (to - from) / steps;
  final s2 = sigma * sigma;
  double at(double rho) {
    final d = r - rho;
    return rho / s2 * math.exp(-d * d / (2 * s2)) * _besselI0e(r * rho / s2);
  }

  var sum = at(from) + at(to);
  for (var i = 1; i < steps; i++) {
    sum += at(from + i * h) * (i.isOdd ? 4 : 2);
  }
  return sum * h / 3;
}

/// Bessel modificada I0 escalada, e^(−x)·I0(x), para x ≥ 0 (Abramowitz y
/// Stegun 9.8.1 y 9.8.2, error relativo < 2·10⁻⁷).
double _besselI0e(double x) {
  if (x <= 3.75) {
    final y = (x / 3.75) * (x / 3.75);
    final i0 =
        1 +
        y *
            (3.5156229 +
                y *
                    (3.0899424 +
                        y *
                            (1.2067492 +
                                y *
                                    (0.2659732 +
                                        y * (0.0360768 + y * 0.0045813)))));
    return i0 * math.exp(-x);
  }
  final y = 3.75 / x;
  final series =
      0.39894228 +
      y *
          (0.01328592 +
              y *
                  (0.00225319 +
                      y *
                          (-0.00157565 +
                              y *
                                  (0.00916281 +
                                      y *
                                          (-0.02057706 +
                                              y *
                                                  (0.02635537 +
                                                      y *
                                                          (-0.01647633 +
                                                              y * 0.00392377)))))));
  return series / math.sqrt(x);
}

/// Círculo de la onda: crece desde [origin] hasta cubrir la pantalla.
class FrCircleClipper extends CustomClipper<Path> {
  /// Crea el círculo de la onda en el avance [progress].
  FrCircleClipper(this.origin, this.progress);

  /// Origen global de la onda; nulo, abajo al centro.
  final Offset? origin;

  /// Avance de la onda, de 0 a 1.
  final double progress;

  @override
  Path getClip(Size size) {
    final center = _centerOf(origin, size);
    final radius = _coverRadius(center, size) * progress;
    return Path()..addOval(Rect.fromCircle(center: center, radius: radius));
  }

  @override
  bool shouldReclip(FrCircleClipper oldClipper) =>
      oldClipper.origin != origin || oldClipper.progress != progress;
}

/// Frente de onda: aro de señal de 1,5 px al 85 % con halo al 30 % y brillo
/// interior al 12 %, que se apaga al crecer.
///
/// El halo y el brillo son trazos desenfocados, pero no se desenfocan en cada
/// frame: se pintan como un solo anillo con un degradado radial cuyas paradas
/// siguen el mismo perfil gaussiano ([_blurredBand]).
class FrRingPainter extends CustomPainter {
  /// Crea el frente de onda de [color] en el avance [progress].
  FrRingPainter({
    required this.origin,
    required this.progress,
    required this.color,
  });

  /// Origen global de la onda; nulo, abajo al centro.
  final Offset? origin;

  /// Avance de la onda, de 0 a 1.
  final double progress;

  /// Color de la señal.
  final Color color;

  /// Brillo interior y halo: desplazamiento, grosor, opacidad y desenfoque
  /// (σ) de cada trazo.
  static const _glows = [(-10.0, 20.0, 0.12, 20.0), (4.0, 8.0, 0.3, 17.0)];

  /// Tramos del degradado del halo.
  static const _steps = 32;

  @override
  void paint(Canvas canvas, Size size) {
    final fade = 1 - progress;
    if (fade <= 0 || progress <= 0) return;
    final center = _centerOf(origin, size);
    final radius = _coverRadius(center, size) * progress;
    _paintGlow(canvas, center, radius, fade);
    canvas.drawCircle(
      center,
      radius + 0.75,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = color.withValues(alpha: 0.85 * fade),
    );
  }

  void _paintGlow(Canvas canvas, Offset center, double radius, double fade) {
    final bands = <(double, double, double, double)>[];
    var inner = double.infinity;
    var outer = 0.0;
    for (final (offset, width, alpha, sigma) in _glows) {
      final mid = radius + offset;
      // Un trazo de radio 0 no pinta nada.
      if (mid <= 0) continue;
      final from = math.max<double>(0, mid - width / 2);
      final to = mid + width / 2;
      bands.add((from, to, alpha * fade, sigma));
      inner = math.min(inner, from - 3 * sigma);
      outer = math.max(outer, to + 3 * sigma);
    }
    if (bands.isEmpty) return;
    inner = math.max(0, inner);
    final colors = <Color>[];
    final stops = <double>[];
    for (var i = 0; i <= _steps; i++) {
      final r = inner + (outer - inner) * i / _steps;
      // Trazos del mismo color, uno sobre otro (`srcOver`).
      var clear = 1.0;
      for (final (from, to, alpha, sigma) in bands) {
        clear *= 1 - alpha * _blurredBand(r, from, to, sigma);
      }
      colors.add(color.withValues(alpha: 1 - clear));
      stops.add(r / outer);
    }
    final paint = Paint()
      ..shader = RadialGradient(
        colors: colors,
        stops: stops,
      ).createShader(Rect.fromCircle(center: center, radius: outer));
    if (inner > 0) {
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = outer - inner;
      canvas.drawCircle(center, (inner + outer) / 2, paint);
    } else {
      canvas.drawCircle(center, outer, paint);
    }
  }

  @override
  bool shouldRepaint(FrRingPainter oldDelegate) =>
      oldDelegate.origin != origin ||
      oldDelegate.progress != progress ||
      oldDelegate.color != color;
}

/// Brillo de CSS (`filter: brightness()`) sobre el contenido opaco que ya
/// está pintado debajo: un gris en `colorDodge` divide cada canal por
/// `1 − gris`, es decir, lo multiplica por [factor]. Sin capas extra.
class FrBrightnessPainter extends CustomPainter {
  /// Crea el brillo de [factor].
  FrBrightnessPainter(this.factor);

  /// Factor de brillo; 1 deja el contenido igual.
  final double factor;

  @override
  void paint(Canvas canvas, Size size) {
    if (factor <= 1) return;
    final dodge = 1 - 1 / factor;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..color = Color.from(alpha: 1, red: dodge, green: dodge, blue: dodge)
        ..blendMode = BlendMode.colorDodge,
    );
  }

  @override
  bool shouldRepaint(FrBrightnessPainter oldDelegate) =>
      oldDelegate.factor != factor;
}

/// Velo negro de opacidad [alpha] sobre el contenido.
class FrVeilPainter extends CustomPainter {
  /// Crea el velo de opacidad [alpha].
  FrVeilPainter(this.alpha);

  /// Opacidad del velo, de 0 a 1.
  final double alpha;

  @override
  void paint(Canvas canvas, Size size) {
    if (alpha <= 0) return;
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = _black.withValues(alpha: alpha),
    );
  }

  @override
  bool shouldRepaint(FrVeilPainter oldDelegate) => oldDelegate.alpha != alpha;
}

/// Superficie de la hoja que crece en la expansión: su degradado, con el
/// radio de la hoja que se endereza al ocupar la pantalla.
class FrExpandSurface extends StatelessWidget {
  /// Crea la superficie con el crecimiento [grow].
  const FrExpandSurface({required this.grow, super.key});

  /// Cuánto creció la superficie, de 0 a 1.
  final double grow;

  @override
  Widget build(BuildContext context) {
    final fr = context.fr;
    return DecoratedBox(
      key: FrTransitions.expandSurfaceKey,
      decoration: ShapeDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [fr.colors.sheetA, fr.colors.sheetB],
          stops: const [0, 0.3],
        ),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(
            lerpDouble(fr.radii.sheet, 0, grow)!,
          ),
        ),
      ),
    );
  }
}
