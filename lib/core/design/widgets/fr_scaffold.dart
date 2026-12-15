import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:frecu/core/design/fr_theme.dart';
import 'package:frecu/core/design/motion/fr_noise.dart';
import 'package:frecu/core/design/motion/fr_transitions.dart';

/// Pantalla de Portadora: fondo `bg0` con retícula de medición y grano, y un
/// dock opcional abajo para las acciones principales.
///
/// Registra cada toque en [FrTouchOrigin] para que la onda nazca del dedo.
class FrScaffold extends StatelessWidget {
  /// Crea una pantalla con [body].
  const FrScaffold({
    required this.body,
    this.dock,
    this.showGrid = true,
    this.showGrain = true,
    this.resizeToAvoidBottomInset = true,
    super.key,
  });

  /// Contenido, dentro del área segura (abajo solo si no hay dock).
  final Widget body;

  /// Acciones fijas abajo, sobre un degradado hacia `bg0`.
  final Widget? dock;

  /// Pinta la retícula de puntos.
  final bool showGrid;

  /// Pinta el grano.
  final bool showGrain;

  /// Encoge el contenido cuando aparece el teclado.
  final bool resizeToAvoidBottomInset;

  @override
  Widget build(BuildContext context) {
    final fr = context.fr;
    final dock = this.dock;
    return Scaffold(
      backgroundColor: fr.colors.bg0,
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      body: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (event) => FrTouchOrigin.record(event.position),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: FrBackdrop(showGrid: showGrid, showGrain: showGrain),
            ),
            // Con el teclado arriba el dock deja de tapar el contenido: el
            // cuerpo termina sobre él, así el campo con foco se desplaza
            // hasta quedar a la vista y no detrás del botón.
            CustomMultiChildLayout(
              delegate: _DockLayout(
                reserveDock:
                    resizeToAvoidBottomInset &&
                    MediaQuery.viewInsetsOf(context).bottom > 0,
              ),
              children: [
                LayoutId(
                  id: _DockSlot.body,
                  child: SafeArea(
                    bottom: dock == null,
                    child: DefaultTextStyle.merge(
                      style: fr.type.body.copyWith(color: fr.colors.tx1),
                      child: body,
                    ),
                  ),
                ),
                if (dock != null)
                  LayoutId(id: _DockSlot.dock, child: _Dock(dock)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

enum _DockSlot { body, dock }

/// Cuerpo a pantalla completa con el dock encima, abajo; con [reserveDock]
/// (teclado arriba) el cuerpo termina donde empieza el dock.
class _DockLayout extends MultiChildLayoutDelegate {
  _DockLayout({required this.reserveDock});

  final bool reserveDock;

  @override
  void performLayout(Size size) {
    var dockHeight = 0.0;
    if (hasChild(_DockSlot.dock)) {
      dockHeight = layoutChild(
        _DockSlot.dock,
        BoxConstraints(
          minWidth: size.width,
          maxWidth: size.width,
          maxHeight: size.height,
        ),
      ).height;
      positionChild(_DockSlot.dock, Offset(0, size.height - dockHeight));
    }
    final bodyHeight = reserveDock
        ? math.max(0, size.height - dockHeight).toDouble()
        : size.height;
    layoutChild(
      _DockSlot.body,
      BoxConstraints.tight(Size(size.width, bodyHeight)),
    );
    positionChild(_DockSlot.body, Offset.zero);
  }

  @override
  bool shouldRelayout(_DockLayout oldDelegate) =>
      oldDelegate.reserveDock != reserveDock;
}

/// Dock del prototipo: relleno 34/20/30 sobre un degradado de `bg0`
/// transparente a `bg0` al 34 %.
class _Dock extends StatelessWidget {
  const _Dock(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bg0 = context.fr.colors.bg0;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [bg0.withValues(alpha: 0), bg0],
          stops: const [0, 0.34],
        ),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          34,
          20,
          30 + MediaQuery.paddingOf(context).bottom,
        ),
        child: child,
      ),
    );
  }
}

/// Punto de la retícula: centro y opacidad.
typedef FrGridDot = ({Offset center, double opacity});

/// Fondo de [FrScaffold]: retícula de puntos y grano, pintados una vez en su
/// propia capa.
class FrBackdrop extends StatelessWidget {
  /// Crea el fondo.
  const FrBackdrop({this.showGrid = true, this.showGrain = true, super.key});

  /// Separación de la retícula.
  static const double gridSpacing = 22;

  /// Opacidad de los puntos arriba.
  static const double gridOpacity = 0.06;

  /// Alto, en fracción de la pantalla, en el que la retícula desaparece.
  static const double gridFade = 0.55;

  /// Opacidad del grano: blanco al 4,5 % fundido en `overlay` sobre el fondo
  /// (`.phone .screen::after` del prototipo), una vez, en [FrGrain.on].
  static const double grainOpacity = 0.045;

  /// Pinta la retícula.
  final bool showGrid;

  /// Pinta el grano.
  final bool showGrain;

  /// Puntos de la retícula en [size]: uno en el centro de cada celda de 22 px,
  /// en tinta al 6 % que se desvanece hasta el 55 % del alto.
  static List<FrGridDot> gridDots(Size size) {
    final fadeEnd = size.height * gridFade;
    return [
      for (var y = gridSpacing / 2; y < fadeEnd; y += gridSpacing)
        for (var x = gridSpacing / 2; x < size.width; x += gridSpacing)
          (center: Offset(x, y), opacity: gridOpacity * (1 - y / fadeEnd)),
    ];
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.infinite,
      painter: _BackdropPainter(
        ink: context.fr.colors.ink,
        ground: context.fr.colors.bg0,
        showGrid: showGrid,
        showGrain: showGrain,
      ),
    ),
  );
}

class _BackdropPainter extends CustomPainter {
  _BackdropPainter({
    required this.ink,
    required this.ground,
    required this.showGrid,
    required this.showGrain,
  });

  final Color ink;
  final Color ground;
  final bool showGrid;
  final bool showGrain;

  @override
  void paint(Canvas canvas, Size size) {
    if (showGrain) canvas.drawRect(Offset.zero & size, Paint()..color = ground);
    if (showGrid) _paintGrid(canvas, size);
    if (showGrain) {
      // El grano ya viene mezclado para este fondo en su mosaico: se pinta
      // con `srcOver`, sin filtros ni mezclas que lean lo de abajo en cada
      // frame.
      canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = ImageShader(
            FrGrain.on(ground),
            TileMode.repeated,
            TileMode.repeated,
            Matrix4.identity().storage,
          ),
      );
    }
  }

  void _paintGrid(Canvas canvas, Size size) {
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

  @override
  bool shouldRepaint(_BackdropPainter oldDelegate) =>
      oldDelegate.ink != ink ||
      oldDelegate.ground != ground ||
      oldDelegate.showGrid != showGrid ||
      oldDelegate.showGrain != showGrain;
}

/// Grano de Portadora: ruido sembrado en un mosaico de 128 × 128 px, igual en
/// cada arranque y pintado una sola vez; se funde en blanco en `overlay`, como
/// el prototipo, una vez por color de fondo ([on]).
abstract final class FrGrain {
  /// Lado del mosaico.
  static const int size = 128;

  /// Semilla del ruido.
  static const int seed = 0x6772616e;

  /// Opacidad máxima de un grano (el `feColorMatrix` del prototipo).
  static const double maxAlpha = 0.55;

  static const int _levels = 8;

  static ui.Image? _tile;

  /// Alfas del mosaico, fila por fila, de 0 a 140 (55 % de 255).
  static Uint8List alphas() {
    final random = FrRandom(seed);
    return Uint8List.fromList([
      for (var i = 0; i < size * size; i++)
        (random.next() * maxAlpha * 255).round(),
    ]);
  }

  /// Mosaico blanco con las alfas del grano; se crea la primera vez.
  static ui.Image get tile => _tile ??= _paintTile();

  /// Fondos con su mosaico fundido, del menos al más reciente.
  static final Map<Color, ui.Image> _mixed = {};

  /// Fondos que se guardan: los dos temas y algún paso de la transición de
  /// tema, que interpola `bg0`.
  static const int _mixedCache = 4;

  /// Mosaico del grano ya mezclado para el fondo [ground]: lo que el blanco al
  /// [FrBackdrop.grainOpacity] fundido en `overlay` le suma, como capa
  /// translúcida que se pinta con `srcOver` y sin filtros. Se crea una vez por
  /// color.
  static ui.Image on(Color ground) {
    final image = _mixed.remove(ground) ?? _mix(ground);
    _mixed[ground] = image;
    if (_mixed.length > _mixedCache) _mixed.remove(_mixed.keys.first);
    return image;
  }

  static ui.Image _mix(Color ground) {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawImage(
      tile,
      Offset.zero,
      Paint()
        ..colorFilter = ColorFilter.mode(
          _overlayWhite(ground),
          BlendMode.modulate,
        ),
    );
    return recorder.endRecording().toImageSync(size, size);
  }

  /// Color, al [FrBackdrop.grainOpacity], que da en `srcOver` lo mismo que el
  /// blanco en `overlay` sobre [ground]: por canal, el doble del fondo si es
  /// oscuro (≤ 0,5) y blanco si es claro.
  static Color _overlayWhite(Color ground) {
    double channel(double value) => value <= 0.5 ? 2 * value : 1;
    return Color.from(
      alpha: FrBackdrop.grainOpacity,
      red: channel(ground.r),
      green: channel(ground.g),
      blue: channel(ground.b),
    );
  }

  static ui.Image _paintTile() {
    final alphas = FrGrain.alphas();
    final buckets = List.generate(_levels, (_) => <double>[]);
    const top = maxAlpha * 255;
    for (var i = 0; i < alphas.length; i++) {
      final level = (alphas[i] / top * _levels).floor().clamp(0, _levels - 1);
      buckets[level].addAll([i % size + 0.5, i ~/ size + 0.5]);
    }
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final paint = Paint()
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.square;
    for (final (level, points) in buckets.indexed) {
      if (points.isEmpty) continue;
      // Máscara blanca: `on` la funde en `overlay` al 4,5 % sobre el fondo.
      paint.color = Color.fromRGBO(
        255,
        255,
        255,
        (level + 0.5) / _levels * maxAlpha,
      );
      canvas.drawRawPoints(
        ui.PointMode.points,
        Float32List.fromList(points),
        paint,
      );
    }
    return recorder.endRecording().toImageSync(size, size);
  }
}
