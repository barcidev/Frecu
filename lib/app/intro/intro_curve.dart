import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:frecu/core/design/widgets/signal_signature.dart';

/// Curva de la intro (`drawSplash`): en el segundo `t`, la portadora plana
/// crece desde el centro (0–0,55 s), se modula (0,5–1,4 s), se pliega en la
/// marca de Frecu (1,35–2,35 s) y se asienta en un radio de 62 px
/// (2,2–3 s).
abstract final class IntroCurve {
  /// Puntos de la curva.
  static const int points = 260;

  /// Segundo en que la curva se asienta en la marca. Su fase avanza como en
  /// el prototipo (`t × 0,25`), pero desfasada para aterrizar aquí justo en
  /// la de la marca (0,6): la intro termina en el logo y se queda en él.
  static const double landAt = 3;

  /// Centro de la curva en una pantalla de [size]: al 40 % del alto.
  static Offset centerOf(Size size) =>
      Offset(size.width / 2, size.height * 0.4);

  /// Punto [i] de [points] en el segundo [t] en una pantalla de [size].
  static Offset pointAt(int i, double t, Size size) {
    const brand = SignatureParams.brand;
    final center = centerOf(size);
    final half = size.width * 0.36;
    final grow = _easeOut(t / 0.55);
    final amp = _easeInOut((t - 0.5) / 0.9) * 54;
    final m = _easeInOut((t - 1.35) / 1);
    final settle = _easeInOut((t - 2.2) / 0.8);
    final radius = lerpDouble(90, 62, settle)!;
    final u = i / points;
    final turn = u * math.pi * 2;
    final wave = Offset(
      center.dx + (u - 0.5) * 2 * half * grow,
      center.dy + math.sin(turn * 3 - t * 3.2) * amp * math.sin(math.pi * u),
    );
    final sign = Offset(
      center.dx +
          math.sin(
                brand.a * turn + brand.phase + math.min(0, t - landAt) * 0.25,
              ) *
              radius,
      center.dy + math.sin(brand.b * turn) * radius,
    );
    return Offset.lerp(wave, sign, m)!;
  }

  /// Opacidad del dial de marcas: aparece entre 0,1 y 0,8 s.
  static double dialAt(double t) => _smooth(0.1, 0.8, t);

  static double _easeOut(double x) {
    final rest = 1 - x.clamp(0.0, 1.0);
    return 1 - rest * rest * rest * rest;
  }

  static double _easeInOut(double x) {
    final t = x.clamp(0.0, 1.0);
    if (t < 0.5) return 8 * t * t * t * t;
    final rest = -2 * t + 2;
    return 1 - rest * rest * rest * rest / 2;
  }

  static double _smooth(double a, double b, double v) {
    final t = ((v - a) / (b - a)).clamp(0.0, 1.0);
    return t * t * (3 - 2 * t);
  }
}

/// Pinta la curva con su brillo verde y el dial de 90 marcas; se repinta
/// con cada cambio de [seconds], sin reconstruir widgets.
class IntroPainter extends CustomPainter {
  /// Crea el pintor con los colores de la curva ([ink]), su brillo ([glow])
  /// y el dial ([ticks]).
  IntroPainter({
    required this.seconds,
    required this.ink,
    required this.glow,
    required this.ticks,
  }) : super(repaint: seconds);

  /// Segundos de la intro.
  final Animation<double> seconds;

  /// Color de la curva.
  final Color ink;

  /// Color del brillo de la curva.
  final Color glow;

  /// Color de las marcas del dial.
  final Color ticks;

  @override
  void paint(Canvas canvas, Size size) {
    final t = seconds.value;
    final path = Path();
    for (var i = 0; i <= IntroCurve.points; i++) {
      final point = IntroCurve.pointAt(i, t, size);
      i == 0
          ? path.moveTo(point.dx, point.dy)
          : path.lineTo(point.dx, point.dy);
    }
    Paint stroke(Color color) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    canvas
      ..drawPath(
        path,
        stroke(glow.withValues(alpha: 0.9))
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      )
      ..drawPath(path, stroke(ink.withValues(alpha: 0.9)));
    _paintDial(canvas, size, IntroCurve.dialAt(t));
  }

  void _paintDial(Canvas canvas, Size size, double alpha) {
    if (alpha <= 0) return;
    final center = IntroCurve.centerOf(size);
    final tick = Paint()..strokeWidth = 1;
    for (var i = 0; i < 90; i++) {
      final angle = i / 90 * math.pi * 2;
      final major = i % 5 == 0;
      final direction = Offset(math.cos(angle), math.sin(angle));
      tick.color = ticks.withValues(alpha: (major ? 0.22 : 0.1) * alpha);
      canvas.drawLine(
        center + direction * 132,
        center + direction * (major ? 141 : 136),
        tick,
      );
    }
  }

  @override
  bool shouldRepaint(IntroPainter oldDelegate) =>
      oldDelegate.seconds != seconds ||
      oldDelegate.ink != ink ||
      oldDelegate.glow != glow ||
      oldDelegate.ticks != ticks;
}
