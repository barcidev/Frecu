// Criterio: al unirse a una frecu por internet donde el `welcome` llega antes de `joinMesh(..., iceServers: ...)`, los `RTCPeerConnection` (tanto las ofertas hacia quienes ya estaban como las respuestas a ofertas recibidas) se crean con los `iceServers` de la frecu y se conservan al reconectar con otro `peerId`.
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

class _FakePc extends Fake implements RTCPeerConnection {
  _FakePc(this.config);

  final Map<String, dynamic> config;
  bool closed = false;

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
  Future<void> close() async => closed = true;
}

class _Rig {
  _Rig() {
    when(() => signaling.messages).thenAnswer((_) => messages.stream);
    when(() => signaling.connectionState).thenAnswer((_) => connection.stream);
    when(() => signaling.send(any())).thenAnswer((invocation) {
      sent.add(invocation.positionalArguments.first as SignalingMessage);
    });
    when(audio.activate).thenAnswer((_) async {});
    when(audio.deactivate).thenAnswer((_) async {});
    when(
      () => audio.devicesStream,
    ).thenAnswer((_) => const Stream<Set<AudioDevice>>.empty());
    when(
      () => audio.webRtcDeviceChanges,
    ).thenAnswer((_) => const Stream<void>.empty());
    when(() => audio.setSpeakerphoneOn(any())).thenAnswer((_) async {});
    when(audio.setSpeakerphoneOnButPreferBluetooth).thenAnswer((_) async {});
  }

  final signaling = _MockSignaling();
  final audio = _MockAudioSession();
  final messages = StreamController<SignalingMessage>.broadcast();
  final connection = StreamController<bool>.broadcast();
  final sent = <SignalingMessage>[];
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

  Iterable<T> sentOf<T extends SignalingMessage>() => sent.whereType<T>();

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

const _host = Participant(id: 'peer_1', displayName: 'Host', isHost: true);
const _appGuest = Participant(id: 'peer_2', displayName: 'App', remote: true);
const _webGuest = Participant(id: 'peer_3', displayName: 'Web', remote: true);

const _iceServers = [
  IceServer.cloudflareStun,
  IceServer(
    urls: ['turn:turn.cloudflare.com:3478?transport=udp'],
    username: 'u1',
    credential: 'c1',
  ),
];

const _expectedIceMaps = [
  {
    'urls': ['stun:stun.cloudflare.com:3478'],
  },
  {
    'urls': ['turn:turn.cloudflare.com:3478?transport=udp'],
    'username': 'u1',
    'credential': 'c1',
  },
];

void main() {
  setUpAll(
    () => registerFallbackValue(const SignalingMessage.ping(timestamp: 0)),
  );

  late _Rig rig;

  setUp(() => rig = _Rig());
  tearDown(() => rig.close());

  test(
    'AC1: cuando welcome llega antes que joinMesh con iceServers, la voz '
    'espera los servidores STUN/TURN para crear las ofertas y respuestas',
    () async {
      // `voice` ya escucha el socket antes del welcome, como en RoomNotifier.
      final voice = rig.voice;

      await rig.send(
        const SignalingMessage.welcome(
          peerId: 'peer_3',
          participants: [_host, _appGuest, _webGuest],
        ),
      );
      // También llega una oferta temprana antes de que termine de pedirse TURN.
      await rig.send(
        const SignalingMessage.offer(
          from: 'peer_4',
          to: 'peer_3',
          sdp: 'early-offer',
        ),
      );

      expect(rig.pcs, isEmpty);
      expect(rig.sentOf<SignalingOfferMessage>(), isEmpty);

      await voice.joinMesh(
        localPeerId: 'peer_3',
        peerIds: const ['peer_1', 'peer_2'],
        iceServers: _iceServers,
      );
      await pumpEventQueue();

      expect(
        rig.sentOf<SignalingOfferMessage>().map((o) => o.to).toSet(),
        {'peer_1', 'peer_2'},
      );
      expect(rig.sentOf<SignalingAnswerMessage>().single.to, 'peer_4');
      expect(rig.pc('peer_1').iceServers, _expectedIceMaps);
      expect(rig.pc('peer_2').iceServers, _expectedIceMaps);
      expect(rig.pc('peer_4').iceServers, _expectedIceMaps);
    },
  );

  test(
    'AC1: al reconectar con un peerId nuevo conserva los iceServers de la '
    'frecu por internet y al salir los limpia',
    () async {
      await rig.voice.joinMesh(
        localPeerId: 'peer_2',
        peerIds: const ['peer_1'],
        iceServers: _iceServers,
      );
      expect(rig.pc('peer_1').iceServers, _expectedIceMaps);

      await rig.send(
        const SignalingMessage.welcome(
          peerId: 'peer_5',
          participants: [
            _host,
            _webGuest,
            Participant(id: 'peer_5', displayName: 'App', remote: true),
          ],
        ),
      );
      await pumpEventQueue();

      expect(rig.pc('peer_1').iceServers, _expectedIceMaps);
      expect(rig.pc('peer_3').iceServers, _expectedIceMaps);

      await rig.voice.leaveMesh();
      expect(rig.peers.iceServers, isEmpty);
    },
  );

  test(
    'AC1: si la malla del mismo par se abrió sin ICE (audio ya iniciado) y '
    'después llegan los iceServers, rehace los enlaces con STUN/TURN',
    () async {
      await rig.voice.initializeAudio();
      await rig.send(
        const SignalingMessage.welcome(
          peerId: 'peer_3',
          participants: [_host, _appGuest, _webGuest],
        ),
      );
      final earlyHost = rig.pc('peer_1');
      final earlyGuest = rig.pc('peer_2');
      expect(earlyHost.iceServers, isEmpty);
      expect(earlyGuest.iceServers, isEmpty);

      await rig.voice.joinMesh(
        localPeerId: 'peer_3',
        peerIds: const ['peer_1', 'peer_2'],
        iceServers: _iceServers,
      );
      await pumpEventQueue();

      expect(earlyHost.closed, isTrue);
      expect(earlyGuest.closed, isTrue);
      expect(rig.pc('peer_1').iceServers, _expectedIceMaps);
      expect(rig.pc('peer_2').iceServers, _expectedIceMaps);
    },
  );
}
