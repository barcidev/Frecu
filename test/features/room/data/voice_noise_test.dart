// Ruido: CUANDO se captura el micrófono en Android ENTONCES se pide la supresión de ruido por software de WebRTC (`noiseSuppressionMode: software`) en `audio.optional`, con el eco en automático; en iOS no se pide.
// Ruido: CUANDO hay ruido constante sobre el umbral fijo en micrófono Abierto ENTONCES deja de contar como voz al llenarse la ventana del piso de ruido, y una voz 10 dB sobre ese piso vuelve a contar.
// Ruido: CUANDO hay silencio, pausas entre palabras o se reinicia el detector ENTONCES el umbral fijo (−36 dBFS) se mantiene, hablar seguido no se corta y la ventana se conserva.
// AC2 (sondeo según el ciclo de vida): CUANDO la app pasa a segundo plano (`paused` o `hidden`) ENTONCES los niveles se leen como mucho cada 500 ms y la calidad de enlace deja de medirse; CUANDO vuelve a `resumed` ENTONCES ambos vuelven al ritmo de AC1 de inmediato.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/room/data/datasources/peer_connection_datasource.dart';
import 'package:frecu/features/room/data/datasources/signaling_client_datasource.dart';
import 'package:frecu/features/room/data/models/signaling_message.dart';
import 'package:frecu/features/room/data/repositories/voice_activity_detector.dart';
import 'package:frecu/features/room/data/repositories/voice_level_sampler.dart';
import 'package:mocktail/mocktail.dart';

class _MockSignaling extends Mock implements SignalingClientDataSource {}

/// Restricciones con las que la frecu pide el micrófono en [isAndroid].
Future<Map<String, dynamic>> _constraints({required bool isAndroid}) async {
  final signaling = _MockSignaling();
  final messages = StreamController<SignalingMessage>.broadcast();
  addTearDown(messages.close);
  when(() => signaling.messages).thenAnswer((_) => messages.stream);

  Map<String, dynamic>? captured;
  final peers = PeerConnectionDataSource(
    signalingClient: signaling,
    isAndroid: isAndroid,
    userMediaFactory: (constraints) async {
      captured = constraints;
      throw UnimplementedError();
    },
  );
  addTearDown(peers.dispose);

  await peers.prepareMedia(capture: true);
  expect(captured, isNotNull);
  return captured!;
}

/// Ruido constante sobre el umbral fijo (−36 dBFS ≈ 0,0158): entre −30,5 y
/// −29,6 dBFS, alternando para que cada lectura cambie, como llegan.
const double _noiseLow = 0.030;
const double _noiseHigh = 0.033;

/// Voz más de 10 dB sobre el ruido (−14 dBFS).
const double _voice = 0.2;

void main() {
  group('restricciones del micrófono', () {
    test('en Android piden la supresión de ruido por software de WebRTC en '
        'audio.optional, con el eco en automático', () async {
      final constraints = await _constraints(isAndroid: true);
      final audio = constraints['audio'] as Map<String, dynamic>;
      final optional = (audio['optional'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      final merged = {for (final item in optional) ...item};

      expect(merged['googEchoCancellation'], isTrue);
      expect(merged['googAutoGainControl'], isTrue);
      expect(merged['googNoiseSuppression'], isTrue);
      expect(merged['noiseSuppressionMode'], 'software');
      expect(merged['googHighpassFilter'], isTrue);
      expect(constraints.toString(), isNot(contains('echoCancellationMode')));
      expect(constraints['video'], isFalse);
    });

    test('en iOS no piden ruido por software (VPIO une eco y ruido)', () async {
      final constraints = await _constraints(isAndroid: false);

      expect(constraints.toString(), isNot(contains('noiseSuppressionMode')));
      expect(constraints['audio'], isA<Map<String, dynamic>>());
      expect(constraints['video'], isFalse);
    });
  });

  group('VoiceActivityDetector con piso de ruido', () {
    late List<bool> changes;
    late VoiceActivityDetector detector;

    setUp(() {
      changes = [];
      detector = VoiceActivityDetector(onChanged: changes.add);
    });

    /// Da [count] lecturas, una cada [voiceLevelInterval], alternando [a] y
    /// [b] (por defecto, el ruido constante).
    Future<void> feed(
      WidgetTester tester,
      int count, {
      double a = _noiseLow,
      double b = _noiseHigh,
    }) async {
      for (var i = 0; i < count; i++) {
        detector.add(i.isEven ? a : b);
        await tester.pump(voiceLevelInterval);
      }
    }

    test('el margen es 10 dB y la ventana 30 lecturas (~3 s)', () {
      expect(openMicNoiseMarginDb, 10);
      expect(openMicNoiseWindow, 30);
      expect(
        voiceLevelInterval * openMicNoiseWindow,
        const Duration(seconds: 3),
      );
      expect(detector.noiseFloor, isNull);
      expect(detector.currentThreshold, detector.threshold);
    });

    testWidgets('el ruido constante deja de contar como voz al llenarse la '
        'ventana y no vuelve a encenderla', (tester) async {
      await feed(tester, 1);
      expect(detector.isActive, isTrue);

      await feed(tester, openMicNoiseWindow + 9);
      expect(detector.noiseFloor, closeTo(_noiseLow, 1e-9));
      expect(detector.isActive, isFalse);
      expect(changes, [true, false]);

      await feed(tester, 50);
      expect(detector.isActive, isFalse);
      expect(changes, [true, false]);
    });

    testWidgets('con ruido, la voz 10 dB sobre el piso cuenta y una más baja '
        'no', (tester) async {
      await feed(tester, openMicNoiseWindow + 10);
      expect(detector.isActive, isFalse);
      changes.clear();

      // 9 dB sobre el piso (0,030 × 2,82 ≈ 0,085): sigue siendo ruido.
      detector.add(0.085);
      expect(detector.isActive, isFalse);

      detector.add(_voice);
      expect(detector.isActive, isTrue);
      expect(changes, [true]);

      detector.add(_noiseLow);
      await tester.pump(openMicVoiceHold);
      expect(changes, [true, false]);
    });

    testWidgets('hablar seguido con pausas entre palabras no se corta, ni '
        'con ruido', (tester) async {
      await feed(tester, openMicNoiseWindow + 10);
      changes.clear();

      // 10 s de voz (300 ms) y pausas con el ruido de fondo (200 ms), una
      // lectura cada 100 ms.
      for (var i = 0; i < 20; i++) {
        await feed(tester, 3, a: _voice, b: _voice * 0.9);
        await feed(tester, 2);
      }
      expect(changes, [true]);
      expect(detector.isActive, isTrue);
      await tester.pump(openMicVoiceHold);
      expect(changes, [true, false]);
    });

    testWidgets('en silencio el umbral sigue siendo el fijo', (tester) async {
      // −60 dBFS de fondo: piso + 10 dB queda bajo −36 dBFS.
      await feed(tester, openMicNoiseWindow + 10, a: 0.001, b: 0.0011);
      expect(detector.noiseFloor, closeTo(0.001, 1e-9));
      expect(detector.currentThreshold, detector.threshold);

      // −34 dBFS: apenas sobre el umbral fijo.
      detector.add(0.02);
      expect(detector.isActive, isTrue);

      detector.add(0.001);
      await tester.pump(openMicVoiceHold);
      expect(detector.isActive, isFalse);
    });

    testWidgets('una pausa más baja que el piso lo baja al instante', (
      tester,
    ) async {
      await feed(tester, openMicNoiseWindow + 10);
      expect(detector.currentThreshold, greaterThan(_noiseHigh));

      detector.add(0.001);
      expect(detector.noiseFloor, closeTo(0.001, 1e-9));
      expect(detector.currentThreshold, detector.threshold);
      await tester.pump(openMicVoiceHold);
    });

    testWidgets('los niveles 0 no cuentan para el piso', (tester) async {
      await feed(tester, openMicNoiseWindow + 10);
      await feed(tester, 40, a: 0, b: 0);
      expect(detector.noiseFloor, closeTo(_noiseLow, 1e-9));

      await feed(tester, 5);
      expect(detector.isActive, isFalse);
      expect(changes, [true, false]);
    });

    testWidgets('reset vuelve al silencio y conserva la ventana: el ruido no '
        'vuelve a encenderla', (tester) async {
      await feed(tester, openMicNoiseWindow + 10);
      detector.reset();
      expect(detector.noiseFloor, closeTo(_noiseLow, 1e-9));

      await feed(tester, 10);
      expect(detector.isActive, isFalse);
      expect(changes, [true, false]);
    });

    testWidgets('AC2: con la retención de segundo plano, hablar seguido con '
        'una lectura cada 500 ms no se corta', (tester) async {
      detector.hold = backgroundVoiceHold;
      // Voz y pausas alternas, una lectura cada 500 ms (segundo plano).
      for (var i = 0; i < 20; i++) {
        detector.add(i.isEven ? _voice : 0.001);
        await tester.pump(backgroundVoiceLevelInterval);
      }
      expect(changes, [true]);
      await tester.pump(backgroundVoiceHold);
      expect(changes, [true, false]);
    });
  });
}
