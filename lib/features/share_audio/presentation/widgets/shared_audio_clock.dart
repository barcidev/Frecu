import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:frecu/features/share_audio/domain/usecases/shared_audio_allowance.dart';

/// Construye con el tiempo del audio compartido en «mm:ss».
typedef SharedAudioClockBuilder = Widget Function(
  BuildContext context,
  String time,
);

/// Tiempo desde que empezó el audio compartido, en «mm:ss», que avanza cada
/// segundo: la franja propia, la isla y la notificación lo muestran.
class SharedAudioClock extends StatefulWidget {
  /// Reloj desde [startedAt]; [now] reemplaza al reloj del teléfono en
  /// pruebas.
  const SharedAudioClock({
    required this.startedAt,
    required this.builder,
    this.now,
    super.key,
  });

  /// Cuándo empezó a compartirse (reloj de este teléfono).
  final DateTime startedAt;

  /// Construye con el tiempo ya formateado.
  final SharedAudioClockBuilder builder;

  /// Hora actual; por defecto `DateTime.now`.
  final DateTime Function()? now;

  /// [elapsed] en «mm:ss»: los minutos no se cortan en 60 y lo negativo es
  /// «00:00».
  static String format(Duration elapsed) {
    final seconds = elapsed.isNegative ? 0 : elapsed.inSeconds;
    final mm = (seconds ~/ 60).toString().padLeft(2, '0');
    final ss = (seconds % 60).toString().padLeft(2, '0');
    return '$mm:$ss';
  }

  @override
  State<SharedAudioClock> createState() => _SharedAudioClockState();
}

class _SharedAudioClockState extends State<SharedAudioClock> {
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = (widget.now ?? DateTime.now)();
    return widget.builder(
      context,
      SharedAudioClock.format(now.difference(widget.startedAt)),
    );
  }
}

/// Construye con lo que queda ya formateado y si queda poco.
typedef SharedAudioCountdownBuilder = Widget Function(
  BuildContext context,
  String left, {
  required bool warning,
});

/// Cuenta atrás del tiempo gratis del audio compartido que se repinta cada
/// segundo.
class SharedAudioCountdown extends StatefulWidget {
  /// Cuenta hasta [endsAt]; [now] reemplaza al reloj del teléfono en
  /// pruebas.
  const SharedAudioCountdown({
    required this.endsAt,
    required this.builder,
    this.now,
    super.key,
  });

  /// Cuándo se acaba el tiempo gratis (reloj de este teléfono).
  final DateTime endsAt;

  /// Construye con lo que queda.
  final SharedAudioCountdownBuilder builder;

  /// Hora actual; por defecto `DateTime.now`.
  final DateTime Function()? now;

  @override
  State<SharedAudioCountdown> createState() => _SharedAudioCountdownState();
}

class _SharedAudioCountdownState extends State<SharedAudioCountdown> {
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final left = widget.endsAt.difference((widget.now ?? DateTime.now)());
    return widget.builder(
      context,
      SharedAudioClock.format(left),
      warning: left <= SharedAudioAllowance.warnBefore,
    );
  }
}
