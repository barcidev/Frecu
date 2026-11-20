// Supresor de viento (épica 20261120): la réplica en Dart del algoritmo
// nativo, probada con señales sintéticas.
// AC1: CUANDO entra voz armónica sin viento ENTONCES no se atenúa más de 1 dB
// respecto al paso alto fijo de 250 Hz.
// AC2: CUANDO entra ruido grave sin estructura y sin voz ENTONCES sale al
// menos 15 dB por debajo del paso alto fijo y cuenta como viento.
// AC3: CUANDO hay voz con viento 10 dB más fuerte ENTONCES la ganancia
// general no baja, el paso alto sube y la banda alta de la voz se conserva.
// AC4: CUANDO se lee `WindSuppressor.kt` ENTONCES sus constantes son las de la
// réplica; y CUANDO entra silencio ENTONCES sale silencio sin `NaN`.
// AC1 (iOS): CUANDO se lee `WindSuppressor.swift` ENTONCES `WindSuppressor` tiene
// las mismas constantes que la réplica.
//
// Calibración con la grabación real (cambio 20261120-supresor-de-viento-
// calibrado-con-la-grabacion):
// AC1: CUANDO al menos 3 de las últimas 5 ventanas tienen tono ENTONCES hay
// voz, se mantiene 250 ms y la ganancia vuelve rápido; las ventanas sueltas
// (1 o 2 de 5) no cuentan.
// AC2: CUANDO no hay voz y el tramo supera −45 dBFS ENTONCES baja la ganancia;
// `lowRatio` solo mueve el paso alto.
// AC3: CUANDO entra soplido sintético (ruido de 500–2000 Hz sin tono)
// ENTONCES baja ≥ 75 % de los tramos y ≥ 12 dB; CUANDO entra voz armónica de
// 150 Hz ENTONCES baja ≤ 3 % de los tramos y < 1 dB.
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'wind_suppressor_model.dart';

const _fullScale = 32768.0;

/// Tono armónico de [f0] Hz (armónicos hasta 3,5 kHz que caen 6 dB por
/// octava, con un vibrato del 3 %) a [levelDb] dBFS RMS.
List<double> _voice(double rate, double seconds, double f0, double levelDb) {
  final n = (rate * seconds).round();
  final out = List<double>.filled(n, 0);
  var phase = 0.0;
  for (var i = 0; i < n; i++) {
    final f = f0 * (1 + 0.03 * math.sin(2 * math.pi * 5 * i / rate));
    phase += 2 * math.pi * f / rate;
    var s = 0.0;
    for (var k = 1; k * f0 < 3500; k++) {
      s += math.sin(k * phase) / k;
    }
    out[i] = s;
  }
  return _scale(out, levelDb);
}

/// Ruido blanco filtrado por [poles] polos de paso bajo a [cutoff] Hz, con
/// ráfagas si [gusts], a [levelDb] dBFS RMS.
List<double> _rumble(
  double rate,
  double seconds,
  double cutoff,
  int poles,
  double levelDb, {
  bool gusts = false,
}) {
  final random = math.Random(7);
  final n = (rate * seconds).round();
  final out = List<double>.filled(n, 0);
  final a = math.exp(-2 * math.pi * cutoff / rate);
  final state = List<double>.filled(poles, 0);
  for (var i = 0; i < n; i++) {
    var x = random.nextDouble() * 2 - 1;
    for (var p = 0; p < poles; p++) {
      state[p] = a * state[p] + (1 - a) * x;
      x = state[p];
    }
    final t = i / rate;
    final gust = gusts
        ? 0.4 + 0.3 * (1 + math.sin(2 * math.pi * 1.3 * t + math.sin(2.3 * t)))
        : 1.0;
    out[i] = x * gust;
  }
  return _scale(out, levelDb);
}

/// Ruido blanco en la banda de 500 a 2000 Hz (Butterworth de 4.º orden a
/// cada lado), sin tono: imita el soplido medido después de WebRTC.
List<double> _blow(double rate, double seconds, double levelDb) {
  final random = math.Random(11);
  final n = (rate * seconds).round();
  final h1 = ModelBiquad.highPass(500, rate, 0.5411961);
  final h2 = ModelBiquad.highPass(500, rate, 1.3065630);
  final l1 = ModelBiquad.lowPass(2000, rate, 0.5411961);
  final l2 = ModelBiquad.lowPass(2000, rate, 1.3065630);
  final out = [
    for (var i = 0; i < n; i++)
      l2.next(l1.next(h2.next(h1.next(random.nextDouble() * 2 - 1)))),
  ];
  return _scale(out, levelDb);
}

/// Pasa [x] por [suppressor] en tramos de 10 ms y devuelve la ganancia (dB)
/// al final de cada tramo.
List<double> _gains(WindSuppressorModel suppressor, List<double> x) {
  final frame = (suppressor.rate / 100).round();
  final gains = <double>[];
  for (var s = 0; s + frame <= x.length; s += frame) {
    final chunk = x.sublist(s, s + frame);
    suppressor.process(chunk);
    x.setRange(s, s + frame, chunk);
    gains.add(20 * math.log(suppressor.gain) / math.ln10);
  }
  return gains;
}

/// Parte de los tramos con la ganancia bajada más de 3 dB.
double _loweredShare(List<double> gains) =>
    gains.where((g) => g < -3).length / gains.length;

List<double> _scale(List<double> x, double levelDb) {
  final rms = math.sqrt(_energy(x, 0) / x.length);
  final factor = _fullScale * math.pow(10, levelDb / 20) / rms;
  return [for (final v in x) v * factor];
}

List<double> _mix(List<double> a, List<double> b) => [
  for (var i = 0; i < a.length; i++) a[i] + b[i],
];

/// Pasa [x] por [process] en tramos de 10 ms.
List<double> _run(
  void Function(List<double>) process,
  List<double> x,
  double rate,
) {
  final frame = (rate / 100).round();
  final y = List<double>.of(x);
  for (var s = 0; s + frame <= y.length; s += frame) {
    final chunk = y.sublist(s, s + frame);
    process(chunk);
    y.setRange(s, s + frame, chunk);
  }
  return y;
}

double _energy(List<double> x, int from) {
  var e = 0.0;
  for (var i = from; i < x.length; i++) {
    e += x[i] * x[i];
  }
  return e;
}

/// Lo que queda por encima de 1 kHz (Butterworth de 4.º orden).
List<double> _above1k(List<double> x, double rate) {
  final a = ModelBiquad.highPass(1000, rate, 0.5411961);
  final b = ModelBiquad.highPass(1000, rate, 1.3065630);
  return [for (final v in x) b.next(a.next(v))];
}

double _db(double ratio) => 10 * math.log(ratio) / math.ln10;

/// `windMaxHz` → `WIND_MAX_HZ`.
String _screaming(String camel) =>
    camel.replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]}').toUpperCase();

/// Constantes `const val NOMBRE = número` de [kotlin].
Map<String, double> _kotlinConstants(String kotlin) => {
  for (final m in RegExp(r'const val (\w+) = (-?[\d.]+)').allMatches(kotlin))
    m[1]!: double.parse(m[2]!),
};

/// Constantes `static let nombre = número` de la clase `WindSuppressor` en
/// [swift].
Map<String, double> _swiftConstants(String swift) {
  final start = swift.indexOf('final class WindSuppressor');
  if (start < 0) return const {};
  final body = swift.substring(start);
  return {
    for (final m in RegExp(
      r'static let (\w+) = (-?[\d.]+)',
    ).allMatches(body.substring(0, body.indexOf('\n  init('))))
      m[1]!: double.parse(m[2]!),
  };
}

void main() {
  const rates = [48000.0, 16000.0];

  for (final rate in rates) {
    for (final f0 in [100.0, 150.0, 220.0, 300.0]) {
      test('AC1: la voz de $f0 Hz a ${rate ~/ 1000} kHz no se atenúa', () {
        final voice = _voice(rate, 3, f0, -25);
        final from = (rate * 1.5).round();
        final suppressor = WindSuppressorModel(rate);
        final out = _run(suppressor.process, voice, rate);
        final base = _run(BaseHighPassModel(rate).process, voice, rate);

        final extra = _db(_energy(base, from) / _energy(out, from));
        expect(extra, lessThanOrEqualTo(1));
        expect(suppressor.voice, isTrue);
      });
    }

    for (final (cutoff, poles) in [(100.0, 2), (60.0, 1), (200.0, 2)]) {
      for (final gusts in [false, true]) {
        test('AC2: el ruido grave a $cutoff Hz (ráfagas: $gusts) a '
            '${rate ~/ 1000} kHz baja 15 dB o más', () {
          final noise = _rumble(rate, 3, cutoff, poles, -8, gusts: gusts);
          final from = (rate * 1.5).round();
          final suppressor = WindSuppressorModel(rate);
          final out = _run(suppressor.process, noise, rate);
          final base = _run(BaseHighPassModel(rate).process, noise, rate);

          final extra = _db(_energy(base, from) / _energy(out, from));
          expect(extra, greaterThanOrEqualTo(15));
          expect(suppressor.voice, isFalse);
          expect(suppressor.windFrames, greaterThan(suppressor.frames ~/ 2));
          expect(
            _db(suppressor.inEnergy / suppressor.outEnergy),
            greaterThanOrEqualTo(15),
          );
        });
      }
    }

    for (final f0 in [110.0, 150.0, 220.0]) {
      test('AC3: la voz de $f0 Hz con viento 10 dB más fuerte a '
          '${rate ~/ 1000} kHz conserva su banda alta', () {
        final voice = _voice(rate, 3, f0, -25);
        final wind = _rumble(rate, 3, 100, 2, -15, gusts: true);
        final from = (rate * 1.5).round();
        final suppressor = WindSuppressorModel(rate);
        final out = _run(suppressor.process, _mix(voice, wind), rate);
        final clean = _run(BaseHighPassModel(rate).process, voice, rate);

        final diff = _db(
          _energy(_above1k(out, rate), from) /
              _energy(_above1k(clean, rate), from),
        );
        expect(diff.abs(), lessThanOrEqualTo(1.5));
        expect(_db(suppressor.gain * suppressor.gain), greaterThan(-1));
        expect(suppressor.cutoff, greaterThan(300));
      });
    }
  }

  group('regla de voz de 3 de 5', () {
    /// Pasa la secuencia de tono por la regla y devuelve si hubo voz.
    List<bool> run(List<double> pitches) {
      final suppressor = WindSuppressorModel(48000);
      return [for (final p in pitches) suppressor.updateVoice(p)];
    }

    test('AC1: una ventana suelta de cada 5 no es voz', () {
      final voiced = run([
        for (var i = 0; i < 100; i++)
          if (i % 5 == 0) 0.9 else 0.2,
      ]);
      expect(voiced, everyElement(isFalse));
    });

    test('AC1: dos ventanas de cada 5 no son voz', () {
      for (final pattern in [
        [0.9, 0.9, 0.2, 0.2, 0.2],
        [0.9, 0.2, 0.9, 0.2, 0.2],
        [0.9, 0.2, 0.2, 0.2, 0.9],
      ]) {
        final voiced = run([for (var i = 0; i < 20; i++) ...pattern]);
        expect(voiced, everyElement(isFalse), reason: '$pattern');
      }
    });

    test('AC1: tres de 5 son voz y se mantiene 250 ms', () {
      final voiced = run([
        0.9, 0.2, 0.9, 0.2, 0.9, //
        for (var i = 0; i < 40; i++) 0.2,
      ]);
      expect(voiced.sublist(0, 4), everyElement(isFalse));
      expect(voiced[4], isTrue);
      // La espera es de 25 tramos contando el que cumplió la regla.
      expect(voiced.sublist(4, 4 + 25), everyElement(isTrue));
      expect(voiced[4 + 25], isFalse);
    });

    test('AC1: las constantes de la regla', () {
      expect(voiceWindowFrames, 5);
      expect(voiceMinFrames, 3);
      expect(voiceHoldS, 0.250);
      expect(gainUpVoiceS, 0.010);
      expect(gateLevelDb, -45);
    });
  });

  for (final rate in rates) {
    final khz = rate ~/ 1000;

    test('AC1: tras el soplido la voz recupera la ganancia en 100 ms a '
        '$khz kHz', () {
      final suppressor = WindSuppressorModel(rate);
      final blow = _gains(suppressor, _blow(rate, 1, -20));
      expect(blow.last, lessThan(-15));
      final voice = _gains(suppressor, _voice(rate, 1, 150, -25));
      final back = voice.indexWhere((g) => g > -1);
      expect(back, inInclusiveRange(0, 10));
    });

    test('AC2: el ruido grave a −55 dBFS no baja la ganancia pero sube '
        'el paso alto a $khz kHz', () {
      final suppressor = WindSuppressorModel(rate);
      final gains = _gains(suppressor, _rumble(rate, 2, 100, 2, -55));
      expect(gains.skip(50), everyElement(greaterThan(-1)));
      expect(suppressor.cutoff, greaterThan(300));
      expect(suppressor.windFrames, 0);
    });

    test('AC3: el soplido sin tono baja 75 % de los tramos y 12 dB a '
        '$khz kHz', () {
      final blow = _blow(rate, 3, -20);
      final suppressor = WindSuppressorModel(rate);
      final out = List<double>.of(blow);
      final gains = _gains(suppressor, out);
      expect(_loweredShare(gains), greaterThanOrEqualTo(0.75));
      expect(_db(_energy(blow, 0) / _energy(out, 0)), greaterThanOrEqualTo(12));
      expect(suppressor.windFrames, greaterThan(suppressor.frames * 3 ~/ 4));
    });

    test('AC3: la voz de 150 Hz baja como mucho 3 % de los tramos y menos '
        'de 1 dB a $khz kHz', () {
      final voice = _voice(rate, 3, 150, -25);
      final suppressor = WindSuppressorModel(rate);
      final out = List<double>.of(voice);
      final gains = _gains(suppressor, out);
      final base = _run(BaseHighPassModel(rate).process, voice, rate);
      expect(_loweredShare(gains), lessThanOrEqualTo(0.03));
      expect(_db(_energy(base, 0) / _energy(out, 0)), lessThan(1));
    });
  }

  test('AC4: Kotlin usa las mismas constantes que la réplica', () {
    final kotlin = _kotlinConstants(
      File('android/app/src/main/kotlin/com/frecu/frecu/WindSuppressor.kt')
          .readAsStringSync(),
    );
    for (final MapEntry(:key, :value) in windSuppressorConstants.entries) {
      expect(kotlin[_screaming(key)], value, reason: key);
    }
  });

  test('AC4: el silencio sale como silencio, sin NaN', () {
    for (final rate in [48000.0, 16000.0]) {
      final suppressor = WindSuppressorModel(rate);
      final out = _run(
        suppressor.process,
        List<double>.filled(rate.round(), 0),
        rate,
      );
      expect(out.every((v) => v == 0), isTrue);
      expect(suppressor.gain.isNaN, isFalse);
      expect(suppressor.windFrames, 0);
    }
  });

  test('AC1: Swift usa las mismas constantes que la réplica', () {
    final swift = _swiftConstants(
      File('ios/Runner/WindSuppressor.swift').readAsStringSync(),
    );
    for (final MapEntry(:key, :value) in windSuppressorConstants.entries) {
      expect(swift[key], value, reason: key);
    }
  });
}
