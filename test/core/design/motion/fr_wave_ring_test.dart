// AC1: CUANDO se entra con la onda ENTONCES su halo se pinta sin `MaskFilter` (un degradado radial centrado en el origen de la onda), y lo que pinta el aro a progreso 0,25, 0,5 y 0,75 coincide con el pintor de develop dentro de 2/255 por canal, con el origen por defecto y con un toque (prueba que compara imágenes).
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/app/theme/app_theme.dart';
import 'package:frecu/core/design/fr_theme.dart';
import 'package:frecu/core/design/motion/fr_transitions.dart';
import 'package:frecu/core/design/tokens/fr_colors.dart';

/// Pantalla de teléfono, como el prototipo (390 × 844).
const screen = Size(390, 844);

/// Diferencia máxima por canal entre el pintor nuevo y el de develop.
const tolerance = 2;

/// Pintor del frente de onda de develop (479917e), con sus dos capas
/// desenfocadas con `MaskFilter.blur`: es la referencia de la imagen.
void paintDevelopRing(
  Canvas canvas,
  Size size, {
  required Offset? origin,
  required double progress,
  required Color color,
}) {
  final fade = 1 - progress;
  if (fade <= 0 || progress <= 0) return;
  final center = origin ?? Offset(size.width / 2, size.height * 640 / 844);
  final dx = math.max(center.dx, size.width - center.dx);
  final dy = math.max(center.dy, size.height - center.dy);
  final radius = (math.sqrt(dx * dx + dy * dy) + 20) * progress;
  const layers = [
    (-10.0, 20.0, 0.12, 20.0),
    (4.0, 8.0, 0.3, 17.0),
    (0.75, 1.5, 0.85, 0.0),
  ];
  for (final (offset, width, alpha, blur) in layers) {
    canvas.drawCircle(
      center,
      math.max(0, radius + offset),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = color.withValues(alpha: alpha * fade)
        ..maskFilter = blur > 0
            ? MaskFilter.blur(BlurStyle.normal, blur)
            : null,
    );
  }
}

/// La onda real, detenida en el valor [value] de su animación.
Widget wave(double value) => MaterialApp(
  theme: AppTheme.dark,
  home: Builder(
    builder: (context) =>
        const FrPageTransitionsBuilder(FrTransition.wave).buildTransitions(
          PageRouteBuilder<void>(pageBuilder: (_, _, _) => const SizedBox()),
          context,
          AlwaysStoppedAnimation<double>(value),
          kAlwaysDismissedAnimation,
          const ColoredBox(color: Colors.black),
        ),
  ),
);

/// El `CustomPaint` del aro: el que envuelve el recorte circular.
final ringFinder = find.byWidgetPredicate(
  (widget) => widget is CustomPaint && widget.child is ClipPath,
);

/// Valor de la animación cuya curva [curve] da [progress] (bisección).
double valueFor(Curve curve, double progress) {
  var low = 0.0;
  var high = 1.0;
  for (var i = 0; i < 60; i++) {
    final mid = (low + high) / 2;
    if (curve.transform(mid) < progress) {
      low = mid;
    } else {
      high = mid;
    }
  }
  return (low + high) / 2;
}

/// Píxeles RGBA de [paint] sobre el fondo `bg0` del tema oscuro.
Future<Uint8List> pixels(
  WidgetTester tester,
  Size size,
  void Function(Canvas canvas) paint,
) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..drawRect(Offset.zero & size, Paint()..color = FrColors.dark.bg0);
  paint(canvas);
  final image = recorder.endRecording().toImageSync(
    size.width.round(),
    size.height.round(),
  );
  final data = await tester.runAsync(image.toByteData);
  image.dispose();
  return data!.buffer.asUint8List();
}

/// Si algún dibujo de [object] cumple [test] con su `Paint`.
bool paintsWith(RenderObject object, bool Function(Paint paint) test) =>
    ((paints..something(
              (method, arguments) => arguments.whereType<Paint>().any(test),
            ))
            as Matcher)
        .matches(object, <dynamic, dynamic>{});

void main() {
  setUp(FrTouchOrigin.clear);
  tearDown(FrTouchOrigin.clear);

  for (final origin in [null, const Offset(60, 120)]) {
    testWidgets(
      'AC1: el halo de la onda se pinta sin MaskFilter y coincide con '
      'develop a 0,25, 0,5 y 0,75 (origen ${origin ?? 'por defecto'})',
      (tester) async {
        tester.view
          ..physicalSize = screen
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        if (origin != null) FrTouchOrigin.record(origin);

        await tester.pumpWidget(wave(0.5));
        final context = tester.element(ringFinder);
        final curve = context.fr.motion.easeOut;
        final color = context.fr.colors.signal;

        for (final target in [0.25, 0.5, 0.75]) {
          final value = valueFor(curve, target);
          final progress = curve.transform(value);
          // `Cubic` resuelve su curva con un error de 0,001.
          expect(progress, closeTo(target, 0.01));
          await tester.pumpWidget(wave(value));

          final ring = tester.widget<CustomPaint>(ringFinder);
          final size = tester.getSize(ringFinder);
          expect(size, screen);

          // Sin `MaskFilter`: el halo es un degradado radial.
          final object = tester.renderObject(ringFinder);
          expect(
            paintsWith(object, (paint) => paint.maskFilter != null),
            isFalse,
            reason: 'progreso $target',
          );
          expect(
            paintsWith(object, (paint) => paint.shader != null),
            isTrue,
            reason: 'progreso $target',
          );

          final now = await pixels(
            tester,
            size,
            (canvas) => ring.foregroundPainter!.paint(canvas, size),
          );
          final before = await pixels(
            tester,
            size,
            (canvas) => paintDevelopRing(
              canvas,
              size,
              origin: origin,
              progress: progress,
              color: color,
            ),
          );
          final ground = await pixels(tester, size, (_) {});
          expect(now.length, before.length);
          var worst = 0;
          var lit = 0;
          for (var i = 0; i < now.length; i++) {
            worst = math.max(worst, (now[i] - before[i]).abs());
            if ((before[i] - ground[i]).abs() > tolerance) lit++;
          }
          // La referencia pinta el aro: no se comparan dos fondos vacíos.
          expect(lit, greaterThan(0), reason: 'progreso $target');
          expect(
            worst,
            lessThanOrEqualTo(tolerance),
            reason: 'progreso $target: diferencia máxima $worst/255',
          );
        }
      },
    );
  }
}
