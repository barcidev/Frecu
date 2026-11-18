// AC1: CUANDO se leen los dispositivos activos ENTONCES `AudioSessionDataSource.readActiveDevices()` devuelve `micDev` (de `in`) y `outDev` (de `out`) sin los nulos o vacíos, y un mapa vacío si el canal falla o responde otra cosa.
// Sonido por Bluetooth al elegirlo: en Android, además de audioswitch, se
// fija el dispositivo de comunicación por `frecu/audio_route`; en iOS la lista
// de dispositivos se vuelve a leer con cada aviso de flutter_webrtc y al
// activar la sesión, para que aparezcan los audífonos (HFP).
import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/room/data/datasources/audio_session_datasource.dart';
import 'package:mocktail/mocktail.dart';

class _MockSession extends Mock implements AudioSession {}

AudioDevice _device(
  String name,
  AudioDeviceType type, {
  bool isInput = false,
  bool isOutput = true,
}) => AudioDevice(
  id: name,
  name: name,
  isInput: isInput,
  isOutput: isOutput,
  type: type,
);

final _speaker = _device('Speaker', AudioDeviceType.builtInSpeaker);
final _watch = _device('Reloj', AudioDeviceType.bluetoothSco);
final _buds = _device('Buds', AudioDeviceType.bluetoothA2dp);
final _hfp = _device(
  'AirPods',
  AudioDeviceType.bluetoothSco,
  isInput: true,
  isOutput: false,
);

/// Lo que se pidió, en orden: audioswitch y el canal nativo.
class _Calls {
  final log = <String>[];

  Future<void> speaker(bool enabled) async =>
      log.add(enabled ? 'webrtc:speaker' : 'webrtc:earpiece');

  Future<void> bluetooth() async => log.add('webrtc:bluetooth');

  Future<bool> route(String route, String? name) async {
    log.add('native:$route${name == null ? '' : ':$name'}');
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    registerFallbackValue(const AudioSessionConfiguration.speech());
  });

  late _MockSession session;
  late _Calls calls;

  setUp(() {
    session = _MockSession();
    calls = _Calls();
    when(() => session.getDevices()).thenAnswer((_) async => {_speaker});
    when(() => session.devicesStream).thenAnswer((_) => const Stream.empty());
    when(() => session.configure(any())).thenAnswer((_) async {});
    when(() => session.setActive(any())).thenAnswer((_) async => true);
  });

  AudioSessionDataSource android({
    Future<bool> Function(String route, String? name)? route,
  }) => AudioSessionDataSource(
    session: session,
    speakerphoneSetter: calls.speaker,
    speakerphoneWithBluetoothSetter: calls.bluetooth,
    communicationRouteSetter: route ?? calls.route,
    webRtcDeviceChanges: const Stream.empty(),
    isAndroid: true,
    isIos: false,
  );

  AudioSessionDataSource ios({Stream<void>? changes}) => AudioSessionDataSource(
    session: session,
    speakerphoneSetter: calls.speaker,
    speakerphoneWithBluetoothSetter: calls.bluetooth,
    communicationRouteSetter: calls.route,
    webRtcDeviceChanges: changes ?? const Stream.empty(),
    isAndroid: false,
    isIos: true,
  );

  group('Android', () {
    test('AC1: Bluetooth pide a audioswitch y después fija el dispositivo de '
        'comunicación con el nombre del Bluetooth de medios', () async {
      when(() => session.getDevices())
          .thenAnswer((_) async => {_speaker, _watch, _buds});

      await android().setSpeakerphoneOnButPreferBluetooth();

      expect(calls.log, ['webrtc:bluetooth', 'native:bluetooth:Buds']);
    });

    test('AC1: sin Bluetooth de medios lo nativo elige sin nombre', () async {
      when(() => session.getDevices()).thenAnswer((_) async => {_watch});

      await android().setSpeakerphoneOnButPreferBluetooth();

      expect(calls.log, ['webrtc:bluetooth', 'native:bluetooth']);
    });

    test('AC2: altavoz y auricular también fijan su dispositivo', () async {
      final source = android();

      await source.setSpeakerphoneOn(true);
      await source.setSpeakerphoneOn(false);

      expect(calls.log, [
        'webrtc:speaker',
        'native:speaker',
        'webrtc:earpiece',
        'native:earpiece',
      ]);
    });

    test('AC3: si lo nativo falla o no aplica, audioswitch ya aplicó la ruta y '
        'no hay error', () async {
      final failing = android(
        route: (route, _) async {
          calls.log.add('native:$route');
          throw MissingPluginException();
        },
      );
      final unsupported = android(route: (_, _) async => false);

      await failing.setSpeakerphoneOnButPreferBluetooth();
      await failing.setSpeakerphoneOn(true);
      await unsupported.setSpeakerphoneOn(false);

      expect(calls.log, [
        'webrtc:bluetooth',
        'native:bluetooth',
        'webrtc:speaker',
        'native:speaker',
        'webrtc:earpiece',
      ]);
    });

    test('la lista de dispositivos es la de audio_session', () async {
      when(() => session.devicesStream)
          .thenAnswer((_) => Stream.value({_speaker, _buds}));

      expect(await android().devicesStream.toList(), [
        {_speaker, _buds},
      ]);
      verifyNever(() => session.getDevices());
    });
  });

  group('iOS', () {
    test(
      'AC4: un aviso de flutter_webrtc vuelve a leer la lista y trae el HFP',
      () async {
        final changes = StreamController<void>.broadcast();
        final seen = <Set<AudioDevice>>[];
        when(() => session.devicesStream)
            .thenAnswer((_) => Stream.value({_speaker}));
        final sub = ios(changes: changes.stream).devicesStream.listen(seen.add);
        await pumpEventQueue();

        when(() => session.getDevices())
            .thenAnswer((_) async => {_speaker, _hfp});
        changes.add(null);
        await pumpEventQueue();

        expect(seen, [
          {_speaker},
          {_speaker, _hfp},
        ]);
        await sub.cancel();
        await changes.close();
      },
    );

    test('AC4: activar la sesión vuelve a leer la lista', () async {
      final seen = <Set<AudioDevice>>[];
      final source = ios();
      final sub = source.devicesStream.listen(seen.add);
      await pumpEventQueue();

      when(() => session.getDevices())
          .thenAnswer((_) async => {_speaker, _hfp});
      await source.activate();
      await pumpEventQueue();

      expect(seen, [
        {_speaker, _hfp},
      ]);
      await sub.cancel();
    });

    test('AC4: una relectura que falla no emite una lista vacía', () async {
      final changes = StreamController<void>.broadcast();
      final seen = <Set<AudioDevice>>[];
      final sub = ios(changes: changes.stream).devicesStream.listen(seen.add);
      await pumpEventQueue();

      when(() => session.getDevices()).thenThrow(PlatformException(code: 'x'));
      changes.add(null);
      await pumpEventQueue();

      expect(seen, isEmpty);
      await sub.cancel();
      await changes.close();
    });

    test('AC5: elegir una ruta no usa el canal nativo de Android', () async {
      final source = ios();

      await source.setSpeakerphoneOnButPreferBluetooth();
      await source.setSpeakerphoneOn(true);
      await source.setSpeakerphoneOn(false);

      expect(calls.log, [
        'webrtc:bluetooth',
        'webrtc:speaker',
        'webrtc:earpiece',
      ]);
    });
  });

  group('Dispositivos activos', () {
    AudioSessionDataSource reading(Future<Object?> Function() reader) =>
        AudioSessionDataSource(
          session: session,
          webRtcDeviceChanges: const Stream.empty(),
          activeDevicesReader: reader,
          isAndroid: true,
          isIos: false,
        );

    test('AC1 (registro): micDev y outDev salen de in y out, sin nulos ni '
        'vacíos', () async {
      expect(
        await reading(
          () async => {'in': 'usb_headset:USB-C to 3.5mm', 'out': 'bt_sco'},
        ).readActiveDevices(),
        {'micDev': 'usb_headset:USB-C to 3.5mm', 'outDev': 'bt_sco'},
      );
      expect(
        await reading(() async => {'in': null, 'out': ''}).readActiveDevices(),
        isEmpty,
      );
    });

    test(
      'AC1 (registro): si el canal falla o responde otra cosa, vacío',
      () async {
        expect(
          await reading(() async => throw MissingPluginException())
              .readActiveDevices(),
          isEmpty,
        );
        expect(await reading(() async => 'x').readActiveDevices(), isEmpty);
      },
    );
  });
}
