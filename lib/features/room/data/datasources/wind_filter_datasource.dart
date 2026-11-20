import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:frecu/core/logging/app_logger.dart';

/// Cadena nativa del micrófono por el canal `frecu/wind_filter`, después del
/// procesado de WebRTC: el supresor de viento (opcional) y la ecualización
/// con limitador (siempre).
class WindFilterDataSource {
  /// Crea la fuente; [invoke] reemplaza al canal en pruebas.
  WindFilterDataSource({
    Future<Object?> Function(String method, Object? arguments)? invoke,
  }) : _invoke = invoke ?? _channelInvoke;

  static const MethodChannel _methods = MethodChannel('frecu/wind_filter');

  final Future<Object?> Function(String method, Object? arguments) _invoke;

  static Future<Object?> _channelInvoke(String method, Object? arguments) =>
      _methods.invokeMethod<Object?>(method, arguments);

  /// Engancha la cadena si aún no lo está y enciende o apaga solo el viento
  /// (la ecualización sigue); devuelve si quedó como se pidió (falla si
  /// WebRTC aún no arrancó o sin la parte nativa).
  Future<bool> setEnabled({required bool enabled}) async {
    try {
      return await _invoke('setEnabled', enabled) == true;
    } on Object catch (e) {
      AppLogger.d('Wind filter unavailable: $e');
      return false;
    }
  }

  /// Viento desde la lectura anterior, para el registro de diagnóstico:
  /// `wind`, porcentaje de tramos de 10 ms con viento, y `windAttDb`, cuánto
  /// bajó la energía en ellos (solo si los hubo). Vacío con el filtro
  /// apagado, sin tramos o sin la parte nativa. La lectura pone a cero los
  /// contadores nativos.
  Future<Map<String, Object?>> stats() async {
    try {
      final raw = await _invoke('stats', null);
      if (raw is! Map) return const {};
      final frames = (raw['frames'] as num?)?.toInt() ?? 0;
      if (frames <= 0) return const {};
      final windFrames = (raw['windFrames'] as num?)?.toInt() ?? 0;
      final input = (raw['inEnergy'] as num?)?.toDouble() ?? 0;
      final output = (raw['outEnergy'] as num?)?.toDouble() ?? 0;
      return {
        'wind': (100 * windFrames / frames).round(),
        if (windFrames > 0 && input > 0 && output > 0)
          'windAttDb':
              (100 * math.log(input / output) / math.ln10).roundToDouble() / 10,
      };
    } on Object catch (e) {
      AppLogger.d('Wind filter stats unavailable: $e');
      return const {};
    }
  }
}
