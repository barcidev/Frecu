import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:frecu/core/design/fr_theme.dart';
import 'package:frecu/core/design/motion/reduced_motion.dart';
import 'package:frecu/core/design/widgets/signal_signature.dart';
import 'package:frecu/i18n/strings.g.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// QR de la invitación (`.qr-frame` y `drawQR`): módulos redondos y ojos de
/// esquina suave en tinta sobre un marco claro en los dos temas, con
/// corrección H y la marca de Frecu al centro, y un haz que lo recorre
/// (quieto con movimiento reducido). El código se codifica una vez por
/// invitación y el haz se repinta aparte, sin volver a pintar el QR ni la
/// sombra del marco con cada tic. Los módulos se pintan una vez por
/// invitación, tamaño y densidad en una imagen (`SnapshotWidget`), así que en
/// pantalla el QR es un solo `drawImageRect` y no cientos de círculos que el
/// raster (Impeller, sin caché de raster) reproduciría en cada cuadro.
class InviteQr extends StatefulWidget {
  /// Crea el QR de [data].
  const InviteQr({required this.data, super.key});

  /// URI de la invitación (`frecu://join?…`).
  final String data;

  /// Lado del marco.
  static const double size = 236;

  /// Lado del código dentro del marco (18 px de margen silencioso).
  static const double _code = 200;

  /// Lado de la marca del centro: 7,2 celdas del QR de 29 del prototipo.
  static const double _mark = _code * 7.2 / 29;

  /// Fondo claro del marco, igual en los dos temas para poder escanearlo.
  static const Color paper = Color(0xFFF4F6F1);

  /// Tinta de los módulos.
  static const Color ink = Color(0xFF0B0D0F);

  @override
  State<InviteQr> createState() => _InviteQrState();
}

class _InviteQrState extends State<InviteQr> {
  /// Módulos de la invitación actual: se rehacen solo si cambia `data`.
  late QrImage _image = InviteQrPainter.encode(widget.data);

  /// Imagen de los módulos: el `SnapshotWidget` la rehace solo si cambian la
  /// densidad o el tamaño, o si se limpia aquí al cambiar la invitación.
  final _snapshot = SnapshotController(allowSnapshotting: true);

  @override
  void didUpdateWidget(InviteQr oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.data != widget.data) {
      _image = InviteQrPainter.encode(widget.data);
      _snapshot.clear();
    }
  }

  @override
  void dispose() {
    _snapshot.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.fr.colors;
    return Container(
      width: InviteQr.size,
      height: InviteQr.size,
      decoration: BoxDecoration(
        color: InviteQr.paper,
        borderRadius: BorderRadius.circular(34),
        border: Border.all(color: c.line2),
        boxShadow: [
          BoxShadow(
            color: c.signal.withValues(alpha: 0.5),
            blurRadius: 60,
            spreadRadius: -20,
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Semantics(
            image: true,
            label: t.room.sheets.invite.qr,
            child: RepaintBoundary(
              child: SnapshotWidget(
                controller: _snapshot,
                autoresize: true,
                child: CustomPaint(
                  key: const Key('invite_qr_code'),
                  size: const Size.square(InviteQr._code),
                  painter: InviteQrPainter(
                    image: _image,
                    ink: InviteQr.ink,
                    hole: InviteQr._mark,
                  ),
                ),
              ),
            ),
          ),
          const _FrecuMark(side: InviteQr._mark),
          if (!context.reduceMotion) Positioned.fill(child: _beam(c.signal)),
        ],
      ),
    );
  }

  /// Haz que recorre el QR, tras su propio `RepaintBoundary` para que cada
  /// tic no repinte el QR ni la sombra del marco.
  Widget _beam(Color color) => RepaintBoundary(
    child: FrLoop(
      builder: (context, seconds) => CustomPaint(
        painter: _ScanBeamPainter(seconds: seconds, color: color),
      ),
    ),
  );
}

/// Pintor del QR de la invitación (`drawQR` del prototipo) sobre el `QrCode`
/// del paquete `qr`: cada módulo oscuro es un punto de 0,8 celdas, los tres
/// ojos son un aro de una celda con radio 2 y un centro de 3 × 3 con radio
/// 1,1, y el cuadro central de lado [hole] queda libre para la marca.
class InviteQrPainter extends CustomPainter {
  /// Pinta [image] en [ink], dejando libre un cuadro central de [hole] px.
  const InviteQrPainter({
    required this.image,
    required this.ink,
    this.hole = 0,
  });

  /// Codifica [data] con corrección de errores H (la marca tapa el centro).
  static QrImage encode(String data) => QrImage(
    QrCode.fromData(data: data, errorCorrectLevel: QrErrorCorrectLevel.H),
  );

  /// Módulos del código: la misma instancia mientras no cambie la
  /// invitación (`QrImage` no define `==`, así que [shouldRepaint] compara
  /// por identidad).
  final QrImage image;

  /// Color de los módulos.
  final Color ink;

  /// Lado del cuadro central sin módulos, en px.
  final double hole;

  @override
  void paint(Canvas canvas, Size size) {
    final n = image.moduleCount;
    final cell = math.min(size.width, size.height) / n;
    final center = Offset(n * cell / 2, n * cell / 2);
    final free = Rect.fromCenter(center: center, width: hole, height: hole);
    final fill = Paint()..color = ink;
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        if (_inEye(x, y, n) || !image.isDark(y, x)) continue;
        final dot = Offset((x + 0.5) * cell, (y + 0.5) * cell);
        if (hole > 0 && free.inflate(cell * 0.5).contains(dot)) continue;
        canvas.drawCircle(dot, cell * 0.4, fill);
      }
    }
    final ring = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = cell;
    for (final (ex, ey) in [(0, 0), (n - 7, 0), (0, n - 7)]) {
      canvas
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              (ex + 0.5) * cell,
              (ey + 0.5) * cell,
              6 * cell,
              6 * cell,
            ),
            Radius.circular(2 * cell),
          ),
          ring,
        )
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH((ex + 2) * cell, (ey + 2) * cell, 3 * cell, 3 * cell),
            Radius.circular(1.1 * cell),
          ),
          fill,
        );
    }
  }

  /// Si el módulo ([x], [y]) es parte de un ojo o de su separador.
  static bool _inEye(int x, int y, int n) =>
      (x < 8 && y < 8) || (x > n - 9 && y < 8) || (x < 8 && y > n - 9);

  @override
  bool shouldRepaint(InviteQrPainter oldDelegate) =>
      oldDelegate.image != image ||
      oldDelegate.ink != ink ||
      oldDelegate.hole != hole;
}

/// Cuadro de tinta del centro del QR con la marca de Frecu.
class _FrecuMark extends StatelessWidget {
  const _FrecuMark({required this.side});

  final double side;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: side,
      height: side,
      decoration: BoxDecoration(
        color: InviteQr.ink,
        borderRadius: BorderRadius.circular(side * 2 / 7.2),
      ),
      child: CustomPaint(
        painter: _FrecuSignaturePainter(
          radius: side / 3,
          color: context.fr.colors.signal,
        ),
      ),
    );
  }
}

/// Marca de Frecu: Lissajous 2:3 con fase 0,6 ([SignatureParams.brand]),
/// quieta y en el verde, que sobre la tinta se ve en los dos temas.
class _FrecuSignaturePainter extends CustomPainter {
  const _FrecuSignaturePainter({required this.radius, required this.color});

  final double radius;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const brand = SignatureParams.brand;
    final center = size.center(Offset.zero);
    final path = Path();
    const steps = 160;
    for (var i = 0; i <= steps; i++) {
      final u = i / steps * math.pi * 2;
      final point =
          center +
          Offset(math.sin(brand.a * u + brand.phase), math.sin(brand.b * u)) *
              radius;
      i == 0
          ? path.moveTo(point.dx, point.dy)
          : path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_FrecuSignaturePainter old) =>
      old.radius != radius || old.color != color;
}

/// Haz de 30 px que baja y sube por el QR en 3,2 s (`qrscan`).
class _ScanBeamPainter extends CustomPainter {
  _ScanBeamPainter({required this.seconds, required this.color})
    : super(repaint: seconds);

  final ValueListenable<double> seconds;
  final Color color;

  static const double _period = 3.2;

  @override
  void paint(Canvas canvas, Size size) {
    final phase = seconds.value % _period / _period;
    final wave = (1 - math.cos(phase * math.pi * 2)) / 2;
    final top = 8 + (size.height - 46) * Curves.easeInOut.transform(wave);
    final band = Rect.fromLTWH(14, top, size.width - 28, 30);
    canvas.drawRRect(
      RRect.fromRectAndRadius(band, const Radius.circular(6)),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0),
            color.withValues(alpha: 0.35),
            color.withValues(alpha: 0),
          ],
        ).createShader(band),
    );
  }

  @override
  bool shouldRepaint(_ScanBeamPainter old) =>
      old.seconds != seconds || old.color != color;
}
