// Rasgos para calibrar el supresor de viento (solo se miden).
// AC4: CUANDO se mide ruido blanco ENTONCES la energía sobre 2 kHz y los
// cruces por cero son altos; CUANDO se mide ruido grave o una voz sintética
// de 150 Hz ENTONCES ambos son bajos; Kotlin usa las mismas constantes.
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'wind_features_model.dart';
import 'wind_suppressor_model.dart';

/// Medianas de energía alta y cruces por tramo de 10 ms de [x].
(double, double) _measure(List<double> x, double rate) {
  final model = WindFeaturesModel(rate);
  final frame = (rate * frameS).round();
  final highs = <double>[];
  final zcrs = <double>[];
  for (var i = 0; i + frame <= x.length; i += frame) {
    model.measure(x.sublist(i, i + frame));
    highs.add(model.highRatio);
    zcrs.add(model.zeroCrossings);
  }
  highs.sort();
  zcrs.sort();
  return (highs[highs.length ~/ 2], zcrs[zcrs.length ~/ 2]);
}

List<double> _white(int n, int seed) {
  final random = math.Random(seed);
  return [for (var i = 0; i < n; i++) (random.nextDouble() * 2 - 1) * 8000];
}

/// Ruido blanco por un paso bajo a 200 Hz (Butterworth de 4.º orden).
List<double> _lowNoise(int n, double rate) {
  final a = ModelBiquad.lowPass(200, rate, 0.5411961);
  final b = ModelBiquad.lowPass(200, rate, 1.3065630);
  return [for (final v in _white(n, 2)) b.next(a.next(v))];
}

/// Voz sintética: 150 Hz con armónicos que bajan hasta 3 kHz.
List<double> _voice(int n, double rate) => [
  for (var i = 0; i < n; i++)
    [
      for (var h = 1; h * 150 <= 3000; h++)
        8000 / h * math.sin(2 * math.pi * 150 * h * i / rate),
    ].reduce((a, b) => a + b),
];

void main() {
  for (final rate in [48000.0, 16000.0]) {
    final n = rate.round();
    final khz = rate ~/ 1000;

    test('AC4: el ruido blanco a $khz kHz tiene energía alta y cruces', () {
      final (high, zcr) = _measure(_white(n, 1), rate);
      expect(high, greaterThan(0.6));
      expect(zcr, greaterThan(0.4));
    });

    test('AC4: el ruido grave a $khz kHz casi no tiene energía alta', () {
      final (high, zcr) = _measure(_lowNoise(n, rate), rate);
      expect(high, lessThan(0.01));
      expect(zcr, lessThan(0.05));
    });

    test('AC4: la voz de 150 Hz a $khz kHz tiene poca energía alta', () {
      final (high, zcr) = _measure(_voice(n, rate), rate);
      expect(high, lessThan(0.05));
      expect(zcr, lessThan(0.1));
    });
  }

  test('AC4: Kotlin usa las mismas constantes que la réplica', () {
    final kotlin = {
      for (final m in RegExp(r'const val (\w+) = (-?[\d.]+)').allMatches(
        File(
          'android/app/src/main/kotlin/com/frecu/frecu/WindFeatures.kt',
        ).readAsStringSync(),
      ))
        m[1]!: double.parse(m[2]!),
    };
    String screaming(String camel) => camel
        .replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]}')
        .toUpperCase();
    for (final MapEntry(:key, :value) in windFeaturesConstants.entries) {
      expect(kotlin[screaming(key)], value, reason: key);
    }
  });
}
