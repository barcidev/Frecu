// Criterio: con `forceRelay` activa, cada RTCPeerConnection de voz se crea con `iceTransportPolicy: 'relay'` (sin ella la clave no existe) y, si no hay servidores TURN, queda un aviso en el log.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:frecu/core/constants/ice_config.dart';
import 'package:frecu/features/room/data/datasources/peer_connection_datasource.dart';
import 'package:frecu/features/room/data/datasources/signaling_client_datasource.dart';
import 'package:frecu/features/room/data/models/signaling_message.dart';
import 'package:logger/logger.dart';
import 'package:mocktail/mocktail.dart';

class _MockSignaling extends Mock implements SignalingClientDataSource {}

class _FakePc extends Fake implements RTCPeerConnection {
  @override
  dynamic Function(RTCIceCandidate candidate)? onIceCandidate;

  @override
  dynamic Function(RTCIceConnectionState state)? onIceConnectionState;

  @override
  Future<RTCSessionDescription> createAnswer([
    Map<String, dynamic> constraints = const {},
  ]) async => RTCSessionDescription('answer-sdp', 'answer');

  @override
  Future<void> setLocalDescription(RTCSessionDescription description) async {}

  @override
  Future<void> setRemoteDescription(RTCSessionDescription description) async {}

  @override
  Future<RTCRtpTransceiver> addTransceiver({
    MediaStreamTrack? track,
    RTCRtpMediaType? kind,
    RTCRtpTransceiverInit? init,
  }) async => throw UnimplementedError();

  @override
  Future<void> close() async {}
}

class _Run {
  final configs = <Map<String, dynamic>>[];
  final warnings = <String>[];
  final infos = <String>[];
}

Future<_Run> _run({
  bool? forceRelay,
  List<Map<String, dynamic>> iceServers = const [],
}) async {
  final run = _Run();
  void listener(LogEvent event) {
    final text = event.message.toString();
    if (event.level == Level.warning) run.warnings.add(text);
    if (event.level == Level.info) run.infos.add(text);
  }

  Logger.addLogListener(listener);
  addTearDown(() => Logger.removeLogListener(listener));

  final signaling = _MockSignaling();
  final messages = StreamController<SignalingMessage>.broadcast();
  addTearDown(messages.close);
  when(() => signaling.messages).thenAnswer((_) => messages.stream);
  when(() => signaling.send(any())).thenReturn(null);

  final peers = PeerConnectionDataSource(
    signalingClient: signaling,
    forceRelay: forceRelay,
    peerConnectionFactory: (config) async {
      run.configs.add(Map<String, dynamic>.of(config));
      return _FakePc();
    },
    userMediaFactory: (_) async => throw UnimplementedError(),
  )..iceServers = iceServers;
  addTearDown(peers.dispose);

  await peers.prepareMedia(capture: false);
  peers.attach('peer_2');
  messages.add(
    const SignalingMessage.offer(from: 'peer_1', to: 'peer_2', sdp: 'o'),
  );
  await pumpEventQueue();
  return run;
}

const _turn = {
  'urls': ['turn:turn.example.com:3478?transport=udp'],
  'username': 'u',
  'credential': 'c',
};

void main() {
  setUpAll(
    () => registerFallbackValue(const SignalingMessage.ping(timestamp: 0)),
  );

  test(
    'AC1: con forceRelay la configuración lleva iceTransportPolicy relay',
    () async {
      final run = await _run(forceRelay: true, iceServers: [_turn]);

      expect(run.configs, isNotEmpty);
      for (final config in run.configs) {
        expect(config['iceTransportPolicy'], 'relay');
      }
    },
  );

  test('AC1: sin forceRelay la clave iceTransportPolicy no existe', () async {
    final run = await _run(forceRelay: false, iceServers: [_turn]);

    expect(run.configs, isNotEmpty);
    for (final config in run.configs) {
      expect(config.containsKey('iceTransportPolicy'), isFalse);
    }
  });

  test('AC1: por defecto sigue la bandera de la compilación', () async {
    final run = await _run(iceServers: [_turn]);

    expect(
      run.configs.first.containsKey('iceTransportPolicy'),
      IceConfig.forceRelay,
    );
  });

  test('AC2: con forceRelay y sin TURN avisa en el log', () async {
    final run = await _run(forceRelay: true);

    expect(run.warnings.any((m) => m.contains('FRECU_FORCE_RELAY')), isTrue);
  });

  test(
    'AC2: con forceRelay y TURN no avisa, y al iniciar deja una línea',
    () async {
      final run = await _run(forceRelay: true, iceServers: [_turn]);

      expect(run.warnings.any((m) => m.contains('FRECU_FORCE_RELAY')), isFalse);
      expect(run.infos.any((m) => m.contains('FRECU_FORCE_RELAY')), isTrue);
    },
  );

  test('AC2: sin forceRelay no avisa', () async {
    final run = await _run(forceRelay: false);

    expect(run.warnings.any((m) => m.contains('FRECU_FORCE_RELAY')), isFalse);
  });
}
