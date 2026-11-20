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
  ///
  /// Con histogramas de rasgos (solo Android) da además, de los tramos de
  /// la ventana: `lowMed`/`lowP90` (porcentaje de energía bajo 250 Hz),
  /// `pitchMed`/`pitchP90` (correlación de tono ×100), `voiced` (porcentaje
  /// de tramos con voz), `inDbMed`/`inDbMax` (nivel de entrada en dBFS),
  /// `hfMed`/`hfP90` (porcentaje de energía sobre 2 kHz) y `zcrMed`/`zcrP90`
  /// (porcentaje de cruces por cero).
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
        ...featureFields(raw),
      };
    } on Object catch (e) {
      AppLogger.d('Wind filter stats unavailable: $e');
      return const {};
    }
  }

  /// Siguiente evento de la captura de depuración (`state` `start`, `done`
  /// o `failed`, `rate` y `frames`), o `null` si no hay, con error o sin la
  /// parte nativa (iOS no la tiene).
  Future<Map<String, Object?>?> captureEvent() async {
    try {
      final raw = await _invoke('captureEvent', null);
      if (raw is! Map || raw['state'] is! String) return null;
      return {
        'state': raw['state'],
        'rate': (raw['rate'] as num?)?.toInt(),
        'frames': (raw['frames'] as num?)?.toInt(),
      };
    } on Object catch (e) {
      AppLogger.d('Wind capture event unavailable: $e');
      return null;
    }
  }

  /// Mediana, p90 y máximos de los histogramas de rasgos de [raw]; vacío
  /// sin ellos.
  static Map<String, Object?> featureFields(Map<Object?, Object?> raw) {
    final frames = (raw['featureFrames'] as num?)?.toInt() ?? 0;
    if (frames <= 0) return const {};
    final voiced = (raw['voicedFrames'] as num?)?.toInt() ?? 0;
    final levelMin = (raw['levelMinDb'] as num?)?.toInt() ?? -120;
    final levelMax = (raw['levelMax'] as num?)?.toDouble();
    final fields = <String, Object?>{};
    void add(String name, Object? hist, [int offset = 0]) {
      if (hist is! List) return;
      final counts = [for (final c in hist) (c as num).toInt()];
      final med = histogramPercentile(counts, 0.5);
      final p90 = histogramPercentile(counts, 0.9);
      if (med != null) fields['${name}Med'] = med + offset;
      if (p90 != null) fields['${name}P90'] = p90 + offset;
    }

    add('low', raw['lowHist']);
    add('pitch', raw['pitchHist']);
    fields['voiced'] = (100 * voiced / frames).round();
    final level = raw['levelHist'];
    if (level is List) {
      final counts = [for (final c in level) (c as num).toInt()];
      final med = histogramPercentile(counts, 0.5);
      if (med != null) fields['inDbMed'] = med + levelMin;
    }
    if (levelMax != null && levelMax > -200) {
      fields['inDbMax'] = (levelMax * 10).roundToDouble() / 10;
    }
    add('hf', raw['highHist']);
    add('zcr', raw['zcrHist']);
    return fields;
  }
}

/// Primer cajón de [counts] en el que lo acumulado llega a la fracción [q]
/// del total; `null` sin cuentas.
int? histogramPercentile(List<int> counts, double q) {
  final total = counts.fold<int>(0, (a, b) => a + b);
  if (total <= 0) return null;
  final target = q * total;
  var sum = 0;
  for (var i = 0; i < counts.length; i++) {
    sum += counts[i];
    if (sum >= target) return i;
  }
  return counts.length - 1;
}
