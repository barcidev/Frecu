// AC9: CUANDO una frecu por internet cumple 3,5 h, o llega un `welcome` por internet, ENTONCES se piden credenciales TURN nuevas y los enlaces nuevos (reconexión, alguien que llega, la toma de la frecu) las usan sin rehacer los vivos (prueba con reloj falso).
import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:frecu/features/room/data/datasources/audio_session_datasource.dart';
import 'package:frecu/features/room/data/datasources/peer_connection_datasource.dart';
import 'package:frecu/features/room/data/datasources/signaling_client_datasource.dart';
import 'package:frecu/features/room/data/models/signaling_message.dart';
import 'package:frecu/features/room/data/repositories/voice_repository_impl.dart';
import 'package:frecu/features/room/domain/entities/ice_server.dart';
import 'package:frecu/features/room/domain/entities/participant.dart';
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

class _FakeSender extends Fake implements RTCRtpSender {}

/// Enlace que recuerda con qué servidores ICE se creó y si se cerró o se
/// reconfiguró.
class _FakePc extends Fake implements RTCPeerConnection {
  _FakePc(this.config);

  final Map<String, dynamic> config;
  bool closed = false;
  bool reconfigured = false;

  List<Map<String, dynamic>> get iceServers =>
      (config['iceServers'] as List<dynamic>).cast<Map<String, dynamic>>();

  @override
  dynamic Function(RTCIceCandidate candidate)? onIceCandidate;

  @override
  dynamic Function(RTCIceConnectionState state)? onIceConnectionState;

  @override
  Future<RTCSessionDescription> createOffer([
    Map<String, dynamic> constraints = const {},
  ]) async => RTCSessionDescription('offer-sdp', 'offer');

  @override
  Future<RTCSessionDescription> createAnswer([
    Map<String, dynamic> constraints = const {},
  ]) async => RTCSessionDescription('answer-sdp', 'answer');

  @override
  Future<void> setLocalDescription(RTCSessionDescription description) async {}

  @override
  Future<void> setRemoteDescription(RTCSessionDescription description) async {}

  @override
  Future<void> addCandidate(RTCIceCandidate candidate) async {}

  @override
  Future<RTCRtpSender> addTrack(
    MediaStreamTrack track, [
    MediaStream? stream,
  ]) async => _FakeSender();

  @override
  Future<void> setConfiguration(Map<String, dynamic> configuration) async =>
      reconfigured = true;

  @override
  Future<void> close() async => closed = true;
}

class _Rig {
  _Rig() {
    when(() => signaling.messages).thenAnswer((_) => messages.stream);
    when(() => signaling.connectionState).thenAnswer((_) => connection.stream);
    when(() => signaling.send(any())).thenReturn(null);
    when(audio.activate).thenAnswer((_) async {});
    when(audio.deactivate).thenAnswer((_) async {});
    when(() => audio.devicesStream)
        .thenAnswer((_) => const Stream<Set<AudioDevice>>.empty());
    when(() => audio.webRtcDeviceChanges)
        .thenAnswer((_) => const Stream<void>.empty());
    when(() => audio.setSpeakerphoneOn(any())).thenAnswer((_) async {});
    when(audio.setSpeakerphoneOnButPreferBluetooth).thenAnswer((_) async {});
    when(() => audio.duckOthers(any())).thenAnswer((_) async {});
  }

  final signaling = _MockSignaling();
  final audio = _MockAudioSession();
  final messages = StreamController<SignalingMessage>.broadcast();
  final connection = StreamController<bool>.broadcast();
  final pcs = <_FakePc>[];

  late final PeerConnectionDataSource peers = PeerConnectionDataSource(
    signalingClient: signaling,
    peerConnectionFactory: (config) async {
      final pc = _FakePc(Map<String, dynamic>.of(config));
      pcs.add(pc);
      return pc;
    },
    userMediaFactory: (_) async => _FakeStream(),
  );

  late final VoiceRepositoryImpl voice = VoiceRepositoryImpl(
    audioSessionDataSource: audio,
    peerConnectionDataSource: peers,
    signalingClientDataSource: signaling,
    isAndroid: false,
    permissionRequester: () async => true,
    settingsOpener: () async => true,
  );

  _FakePc pc(String peerId) => peers.peerConnections[peerId]! as _FakePc;

  Future<void> send(SignalingMessage message) async {
    messages.add(message);
    await pumpEventQueue();
  }

  Future<void> close() async {
    await voice.dispose();
    await messages.close();
    await connection.close();
  }
}

const _host = Participant(id: 'peer_1', displayName: 'Andrés', isHost: true);
const _leo = Participant(id: 'peer_2', displayName: 'Leo', remote: true);

List<IceServer> _servers(String user) => [
  IceServer.cloudflareStun,
  IceServer(
    urls: const ['turn:turn.cloudflare.com:3478?transport=udp'],
    username: user,
    credential: 'clave-$user',
  ),
];

List<Map<String, dynamic>> _maps(String user) => [
  {
    'urls': ['stun:stun.cloudflare.com:3478'],
  },
  {
    'urls': ['turn:turn.cloudflare.com:3478?transport=udp'],
    'username': user,
    'credential': 'clave-$user',
  },
];

void main() {
  setUpAll(
    () => registerFallbackValue(const SignalingMessage.ping(timestamp: 0)),
  );

  late _Rig rig;

  setUp(() => rig = _Rig());
  tearDown(() => rig.close());

  test('AC9: con credenciales nuevas los enlaces vivos siguen y quien llega '
      'después las usa', () async {
    await rig.voice.joinMesh(
      localPeerId: 'peer_3',
      peerIds: const ['peer_1'],
      iceServers: _servers('u1'),
    );
    final live = rig.pc('peer_1');
    expect(live.iceServers, _maps('u1'));

    rig.voice.useIceServers(_servers('u2'));
    await pumpEventQueue();

    expect(rig.pcs, [live], reason: 'no se rehace ningún enlace');
    expect(live.closed, isFalse);
    expect(live.reconfigured, isFalse);
    expect(rig.peers.iceServers, _maps('u2'));

    // Alguien llega y ofrece.
    await rig.send(
      const SignalingMessage.offer(from: 'peer_4', to: 'peer_3', sdp: 'offer'),
    );
    expect(rig.pc('peer_4').iceServers, _maps('u2'));
    expect(identical(rig.pc('peer_1'), live), isTrue);
  });

  test('AC9: al reconectar con otro id, los enlaces nuevos usan las '
      'credenciales renovadas', () async {
    await rig.voice.joinMesh(
      localPeerId: 'peer_3',
      peerIds: const ['peer_1'],
      iceServers: _servers('u1'),
    );
    rig.voice.useIceServers(_servers('u2'));

    await rig.send(
      const SignalingMessage.welcome(
        peerId: 'peer_5',
        participants: [
          _host,
          _leo,
          Participant(id: 'peer_5', displayName: 'Ana', remote: true),
        ],
      ),
    );

    expect(rig.pc('peer_1').iceServers, _maps('u2'));
    expect(rig.pc('peer_2').iceServers, _maps('u2'));
  });

  test('AC9: al volver a su lugar (reconexión o toma de la frecu) solo los '
      'enlaces caídos se rehacen, con las credenciales renovadas', () async {
    await rig.voice.joinMesh(
      localPeerId: 'peer_3',
      peerIds: const ['peer_1', 'peer_2'],
      iceServers: _servers('u1'),
    );
    final host = rig.pc('peer_1');
    final leo = rig.pc('peer_2');
    host.onIceConnectionState!(
      RTCIceConnectionState.RTCIceConnectionStateConnected,
    );
    leo.onIceConnectionState!(
      RTCIceConnectionState.RTCIceConnectionStateFailed,
    );

    rig.connection.add(false);
    await pumpEventQueue();
    rig.voice.useIceServers(_servers('u2'));
    await rig.send(
      const SignalingMessage.welcome(
        peerId: 'peer_3',
        participants: [
          _host,
          _leo,
          Participant(id: 'peer_3', displayName: 'Ana', remote: true),
        ],
      ),
    );

    expect(identical(rig.pc('peer_1'), host), isTrue);
    expect(host.closed, isFalse);
    expect(host.reconfigured, isFalse);
    expect(leo.closed, isTrue);
    expect(rig.pc('peer_2').iceServers, _maps('u2'));
  });

  test('AC9: fuera de una frecu, o sin servidores, no cambia nada', () async {
    await rig.voice.joinMesh(
      localPeerId: 'peer_3',
      peerIds: const ['peer_1'],
      iceServers: _servers('u1'),
    );
    rig.voice.useIceServers(const []);
    expect(rig.peers.iceServers, _maps('u1'));

    await rig.voice.leaveMesh();
    rig.voice.useIceServers(_servers('u2'));
    expect(rig.peers.iceServers, isEmpty);

    // La frecu siguiente, en la red local, no hereda nada.
    await rig.voice.joinMesh(localPeerId: 'peer_9', peerIds: const ['peer_1']);
    expect(rig.pc('peer_1').iceServers, isEmpty);
  });
}
