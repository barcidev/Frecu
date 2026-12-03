// AC3: CUANDO se pinta una pantalla con grano (`FrBackdrop`) ENTONCES no se usa `BlendMode.overlay` ni `colorFilter` en cada frame (mosaico pre-mezclado sobre el fondo, pintado con `srcOver`), y los píxeles quedan iguales en 8 bits que con la mezcla anterior en tema oscuro y claro. Solo los puntos de la retícula pueden diferir en 1/255, porque la mezcla anterior los aclaraba menos de un nivel (prueba que compara imágenes).
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/app/theme/app_theme.dart';
import 'package:frecu/core/design/tokens/fr_colors.dart';
import 'package:frecu/core/design/widgets/fr_scaffold.dart';

/// Superficie de la prueba en píxeles lógicos (la de `tester.view`).
const surface = Size(800, 600);

/// Retícula de develop (479917e): una tanda de puntos por fila.
void paintDevelopGrid(Canvas canvas, Size size, Color ink) {
  final rows = <double, List<double>>{};
  final opacities = <double, double>{};
  for (final dot in FrBackdrop.gridDots(size)) {
    rows.putIfAbsent(dot.center.dy, () => []).addAll([
      dot.center.dx,
      dot.center.dy,
    ]);
    opacities[dot.center.dy] = dot.opacity;
  }
  final paint = Paint()
    ..strokeWidth = 2.3
    ..strokeCap = StrokeCap.round;
  for (final MapEntry(key: y, value: points) in rows.entries) {
    canvas.drawRawPoints(
      ui.PointMode.points,
      Float32List.fromList(points),
      paint..color = ink.withValues(alpha: opacities[y]),
    );
  }
}

/// Fondo de develop (479917e): `bg0`, la retícula y, si [grain], el grano
/// blanco al 4,5 % fundido en `overlay` sobre toda la pantalla en cada frame.
void paintDevelopBackdrop(
  Canvas canvas,
  Size size,
  FrColors colors, {
  required bool grain,
}) {
  canvas.drawRect(Offset.zero & size, Paint()..color = colors.bg0);
  paintDevelopGrid(canvas, size, colors.ink);
  if (!grain) return;
  canvas.drawRect(
    Offset.zero & size,
    Paint()
      ..shader = ImageShader(
        FrGrain.tile,
        TileMode.repeated,
        TileMode.repeated,
        Matrix4.identity().storage,
      )
      ..colorFilter = const ColorFilter.mode(
        Color.fromRGBO(255, 255, 255, 0.045),
        BlendMode.modulate,
      )
      ..blendMode = BlendMode.overlay,
  );
}

/// Bytes RGBA de [image].
Future<Uint8List> rgba(ui.Image image) async {
  final data = await image.toByteData();
  return data!.buffer.asUint8List();
}

/// Imagen del fondo de develop en [surface].
Future<Uint8List> renderDevelop(FrColors colors, {required bool grain}) async {
  final recorder = ui.PictureRecorder();
  paintDevelopBackdrop(Canvas(recorder), surface, colors, grain: grain);
  final picture = recorder.endRecording();
  return rgba(
    await picture.toImage(surface.width.toInt(), surface.height.toInt()),
  );
}

/// Imagen de la capa de [FrBackdrop] montado con [theme].
Future<Uint8List> renderBackdrop(WidgetTester tester, ThemeData theme) async {
  await tester.pumpWidget(MaterialApp(theme: theme, home: const FrBackdrop()));
  // MaterialApp anima el cambio de tema: se espera a que termine.
  await tester.pumpAndSettle();
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find
        .descendant(
          of: find.byType(FrBackdrop),
          matching: find.byType(RepaintBoundary),
        )
        .first,
  );
  final pixels = await tester.runAsync(
    () async => rgba(await boundary.toImage()),
  );
  return pixels!;
}

/// Canal de 8 bits de un componente de color en [0, 1].
int channel(double value) => (value * 255).round();

final themes = [
  (AppTheme.dark, FrColors.dark),
  (AppTheme.light, FrColors.light),
];

/// Pinta el grano como un mosaico con `srcOver`, sin filtro de color.
bool isPremixedGrain(Symbol method, List<dynamic> arguments) {
  if (method != #drawRect) return false;
  final paint = arguments[1] as Paint;
  return paint.shader is ImageShader &&
      paint.blendMode == BlendMode.srcOver &&
      paint.colorFilter == null;
}

/// Ninguna pintura lleva `overlay` ni filtro de color.
bool hasNoOverlayNorFilter(Symbol method, List<dynamic> arguments) =>
    arguments.whereType<Paint>().every(
      (paint) =>
          paint.blendMode != BlendMode.overlay && paint.colorFilter == null,
    );

void main() {
  group('FrBackdrop', () {
    testWidgets(
      'AC3: se ve igual que el grano en overlay de develop, en tema oscuro y claro',
      (tester) async {
        for (final (theme, colors) in themes) {
          final actual = await renderBackdrop(tester, theme);
          final reference = await tester.runAsync(
            () async => (
              develop: await renderDevelop(colors, grain: true),
              grid: await renderDevelop(colors, grain: false),
            ),
          );
          final develop = reference!.develop;
          final grid = reference.grid;
          final ground = [
            channel(colors.bg0.r),
            channel(colors.bg0.g),
            channel(colors.bg0.b),
          ];

          expect(actual.length, develop.length);
          var groundMismatches = 0;
          var gridDelta = 0;
          for (var i = 0; i < actual.length; i += 4) {
            final onGrid =
                grid[i] != ground[0] ||
                grid[i + 1] != ground[1] ||
                grid[i + 2] != ground[2];
            for (var c = i; c < i + 4; c++) {
              final delta = (actual[c] - develop[c]).abs();
              if (onGrid) {
                gridDelta = math.max(gridDelta, delta);
              } else if (delta != 0) {
                groundMismatches++;
              }
            }
          }
          expect(
            groundMismatches,
            0,
            reason: 'fuera de la retícula, iguales en 8 bits (bg0 $ground)',
          );
          expect(
            gridDelta,
            lessThanOrEqualTo(1),
            reason: 'sobre la retícula, como mucho 1/255 (bg0 $ground)',
          );
        }
      },
    );

    testWidgets(
      'AC3: pinta el mosaico ya mezclado con srcOver, sin overlay ni colorFilter',
      (tester) async {
        for (final (theme, _) in themes) {
          await tester.pumpWidget(
            MaterialApp(theme: theme, home: const FrBackdrop()),
          );
          await tester.pumpAndSettle();

          expect(find.byType(FrBackdrop), paints..something(isPremixedGrain));
          expect(
            find.byType(FrBackdrop),
            paints..everything(hasNoOverlayNorFilter),
          );
        }
      },
    );
  });
}
