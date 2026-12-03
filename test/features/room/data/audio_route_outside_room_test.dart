// AC10: CUANDO no hay frecu y se conectan o desconectan audífonos ENTONCES Frecu no cambia la ruta de audio del sistema (solo recuerda la elegida y la aplica al entrar); CUANDO se sale ENTONCES una reaplicación pendiente no vuelve a fijar la ruta (prueba).
import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:frecu/features/room/data/datasources/audio_session_datasource.dart';
import 'package:frecu/features/room/data/datasources/peer_connection_datasource.dart';
import 'package:frecu/features/room/data/datasources/signaling_client_datasource.dart';
import 'package:frecu/features/room/data/models/signaling_message.dart';
import 'package:frecu/features/room/data/repositories/voice_repository_impl.dart';
import 'package:frecu/features/room/domain/entities/audio_route.dart';
import 'package:mocktail/mocktail.dart';

class _MockSignaling extends Mock implements SignalingClientDataSource {}

class _MockAudioSession extends Mock implements AudioSessionDataSource {}

class _FakeTrack extends Fake implements MediaStreamTrack {
  @override
  bool enabled = true;

  @override
  Future<void> stop() async {}
}

class _FakeStream extends Fake implements MediaStream {
  final _FakeTrack track = _FakeTrack();

  @override
  List<MediaStreamTrack> getAudioTracks() => [track];

  @override
  List<MediaStreamTrack> getTracks() => [track];

  @override
  Future<void> dispose() async {}
}

class _Rig {
  _Rig() {
    when(() => signaling.messages).thenAnswer((_) => messages.stream);
    when(() => signaling.connectionState).thenAnswer((_) => connection.stream);
    when(() => signaling.send(any())).thenReturn(null);
    when(audio.activate).thenAnswer((_) async {});
    when(audio.deactivate).thenAnswer((_) async {});
    when(() => audio.devicesStream).thenAnswer((_) => devices.stream);
    when(() => audio.webRtcDeviceChanges)
        .thenAnswer((_) => webRtcDevices.stream);
    when(() => audio.setSpeakerphoneOn(any())).thenAnswer((_) async {});
    when(audio.setSpeakerphoneOnButPreferBluetooth).thenAnswer((_) async {});
    when(() => audio.duckOthers(any())).thenAnswer((_) async {});
  }

  final signaling = _MockSignaling();
  final audio = _MockAudioSession();
  final messages = StreamController<SignalingMessage>.broadcast();
  final connection = StreamController<bool>.broadcast();
  final devices = StreamController<Set<AudioDevice>>.broadcast();
  final webRtcDevices = StreamController<void>.broadcast();

  /// Voz de Android: escucha también al gestor de audio de WebRTC.
  VoiceRepositoryImpl voice() => VoiceRepositoryImpl(
    audioSessionDataSource: audio,
    peerConnectionDataSource: PeerConnectionDataSource(
      signalingClient: signaling,
      userMediaFactory: (_) async => _FakeStream(),
    ),
    signalingClientDataSource: signaling,
    isAndroid: true,
    permissionRequester: () async => true,
    settingsOpener: () async => true,
  );

  Future<void> connect(Set<AudioDevice> connected) async {
    devices.add(connected);
    await pumpEventQueue();
  }

  /// Ninguna llamada que cambie la salida del sistema.
  void expectNoRouteApplied() {
    verifyNever(() => audio.setSpeakerphoneOn(any()));
    verifyNever(audio.setSpeakerphoneOnButPreferBluetooth);
  }

  Future<void> close() async {
    await messages.close();
    await connection.close();
    await devices.close();
    await webRtcDevices.close();
  }
}

AudioDevice _device(String id, String name, AudioDeviceType type) =>
    AudioDevice(id: id, name: name, type: type, isInput: false, isOutput: true);

final _speaker = _device('speaker', 'Altavoz', AudioDeviceType.builtInSpeaker);
final _buds = _device('buds', 'Galaxy Buds', AudioDeviceType.bluetoothA2dp);
final _wired = _device('wired', 'Audífonos', AudioDeviceType.wiredHeadphones);

void main() {
  setUpAll(
    () => registerFallbackValue(const SignalingMessage.ping(timestamp: 0)),
  );

  late _Rig rig;

  setUp(() => rig = _Rig());
  tearDown(() => rig.close());

  test('AC10: sin frecu, conectar y desconectar audífonos solo recuerda la '
      'ruta y no cambia la del sistema', () async {
    final voice = rig.voice();
    await rig.connect({_speaker});

    await rig.connect({_speaker, _buds});
    expect(await voice.watchAudioRoute().first, AudioRoute.bluetooth);
    await rig.connect({_speaker});
    expect(await voice.watchAudioRoute().first, AudioRoute.speaker);
    await rig.connect({_speaker, _wired});
    expect(await voice.watchAudioRoute().first, AudioRoute.earpiece);

    // Tampoco reaplica si el gestor de audio de WebRTC avisa de un cambio.
    rig.webRtcDevices.add(null);
    await Future<void>.delayed(const Duration(milliseconds: 400));

    rig.expectNoRouteApplied();
    await voice.dispose();
  });

  test('AC10: tras salir de la frecu, conectar audífonos Bluetooth no los fija '
      'y desconectarlos no fija el altavoz', () async {
    final voice = rig.voice();
    await rig.connect({_speaker});
    await voice.joinMesh(localPeerId: 'peer_2', peerIds: const []);
    await voice.leaveMesh();
    clearInteractions(rig.audio);

    await rig.connect({_speaker, _buds});
    expect(await voice.watchAudioRoute().first, AudioRoute.bluetooth);
    await rig.connect({_speaker});
    expect(await voice.watchAudioRoute().first, AudioRoute.speaker);

    rig.expectNoRouteApplied();
    await voice.dispose();
  });

  test('AC10: al entrar a la frecu se aplica la ruta recordada fuera de '
      'ella', () async {
    final voice = rig.voice();
    await rig.connect({_speaker, _buds});
    rig.expectNoRouteApplied();

    await voice.joinMesh(localPeerId: 'peer_2', peerIds: const []);

    verify(rig.audio.setSpeakerphoneOnButPreferBluetooth).called(1);
    verifyNever(() => rig.audio.setSpeakerphoneOn(any()));
    await voice.dispose();
  });

  test('AC10: dentro de la frecu, los audífonos y la elección a mano siguen '
      'cambiando la ruta del sistema', () async {
    final voice = rig.voice();
    await rig.connect({_speaker});
    await voice.joinMesh(localPeerId: 'peer_2', peerIds: const []);
    clearInteractions(rig.audio);

    await rig.connect({_speaker, _buds});
    verify(rig.audio.setSpeakerphoneOnButPreferBluetooth).called(1);
    await rig.connect({_speaker});
    verify(() => rig.audio.setSpeakerphoneOn(true)).called(1);

    final result = await voice.setAudioRoute(AudioRoute.earpiece);
    expect(result.isSuccess, isTrue);
    verify(() => rig.audio.setSpeakerphoneOn(false)).called(1);
    await voice.dispose();
  });

  test('AC10: al salir, una reaplicación pendiente no vuelve a fijar la '
      'ruta', () async {
    final voice = rig.voice();
    await voice.joinMesh(localPeerId: 'peer_2', peerIds: const []);
    clearInteractions(rig.audio);

    // El gestor de audio de WebRTC cambió de salida justo antes de salir.
    rig.webRtcDevices.add(null);
    await pumpEventQueue();
    await voice.leaveMesh();
    await Future<void>.delayed(const Duration(milliseconds: 400));

    verify(rig.audio.deactivate).called(1);
    rig.expectNoRouteApplied();
    await voice.dispose();
  });

  test('AC10: al salir, un cambio de ruta que esperaba en cola no se '
      'aplica', () async {
    final voice = rig.voice();
    await voice.joinMesh(localPeerId: 'peer_2', peerIds: const []);
    final slow = Completer<void>();
    when(() => rig.audio.setSpeakerphoneOn(false))
        .thenAnswer((_) => slow.future);
    clearInteractions(rig.audio);

    // Un cambio en curso y otro esperando detrás de él.
    unawaited(voice.setAudioRoute(AudioRoute.earpiece));
    await pumpEventQueue();
    final queued = voice.setAudioRoute(AudioRoute.bluetooth);
    await voice.leaveMesh();
    slow.complete();
    expect((await queued).isSuccess, isTrue);
    await pumpEventQueue();

    verifyNever(rig.audio.setSpeakerphoneOnButPreferBluetooth);
    await voice.dispose();
  });
}
