// AC7: CUANDO llega el `welcome` con el mismo id ENTONCES la voz solo rehace los enlaces caídos (reconectando, desconectados o inexistentes con alguien de la lista): ofrece de nuevo solo a esas personas y conserva los demás enlaces. Quien recibe esa `offer` sobre un enlace ya negociado cierra el viejo y responde con uno nuevo.
import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:frecu/features/room/data/datasources/audio_session_datasource.dart';
import 'package:frecu/features/room/data/datasources/peer_connection_datasource.dart';
import 'package:frecu/features/room/data/datasources/signaling_client_datasource.dart';
import 'package:frecu/features/room/data/models/signaling_message.dart';
import 'package:frecu/features/room/data/repositories/voice_repository_impl.dart';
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
  _FakeStream(this.track);

  final _FakeTrack track;

  @override
  List<MediaStreamTrack> getAudioTracks() => [track];

  @override
  List<MediaStreamTrack> getTracks() => [track];

  @override
  Future<void> dispose() async {}
}

class _FakeSender extends Fake implements RTCRtpSender {}

class _FakePc extends Fake implements RTCPeerConnection {
  bool closed = false;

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

/// Señalización, sesión de audio y WebRTC de mentira para una voz real.
class _Rig {
  _Rig() {
    when(() => signaling.messages).thenAnswer((_) => messages.stream);
    when(() => signaling.connectionState).thenAnswer((_) => connection.stream);
    when(() => signaling.send(any())).thenAnswer((invocation) {
      sent.add(invocation.positionalArguments.first as SignalingMessage);
    });
    when(audio.activate).thenAnswer((_) async {});
    when(audio.deactivate).thenAnswer((_) async {});
    when(() => audio.devicesStream)
        .thenAnswer((_) => const Stream<Set<AudioDevice>>.empty());
    when(() => audio.webRtcDeviceChanges)
        .thenAnswer((_) => const Stream<void>.empty());
    when(() => audio.setSpeakerphoneOn(any())).thenAnswer((_) async {});
    when(audio.setSpeakerphoneOnButPreferBluetooth).thenAnswer((_) async {});
  }

  final signaling = _MockSignaling();
  final audio = _MockAudioSession();
  final messages = StreamController<SignalingMessage>.broadcast();
  final connection = StreamController<bool>.broadcast();
  final sent = <SignalingMessage>[];
  final streams = <_FakeStream>[];

  late final PeerConnectionDataSource peers = PeerConnectionDataSource(
    signalingClient: signaling,
    peerConnectionFactory: (_) async => _FakePc(),
    userMediaFactory: (_) async {
      final stream = _FakeStream(_FakeTrack());
      streams.add(stream);
      return stream;
    },
  );

  late final VoiceRepositoryImpl voice = VoiceRepositoryImpl(
    audioSessionDataSource: audio,
    peerConnectionDataSource: peers,
    signalingClientDataSource: signaling,
    isAndroid: false,
    permissionRequester: () async => true,
    settingsOpener: () async => true,
  );

  _FakeTrack get track => streams.single.track;

  /// El enlace de voz con [peerId].
  _FakePc pc(String peerId) => peers.peerConnections[peerId]! as _FakePc;

  Iterable<T> sentOf<T extends SignalingMessage>() => sent.whereType<T>();

  Future<void> send(SignalingMessage message) async {
    messages.add(message);
    await pumpEventQueue();
  }

  /// Se cae el socket de señalización.
  Future<void> drop() async {
    connection.add(false);
    await pumpEventQueue();
  }

  /// La voz de `peer_3` en la frecu de `peer_1` con `peer_2`.
  Future<void> join() =>
      voice.joinMesh(localPeerId: 'peer_3', peerIds: ['peer_1', 'peer_2']);

  /// El enlace con [peerId] pasa a [state].
  Future<void> ice(String peerId, RTCIceConnectionState state) async {
    pc(peerId).onIceConnectionState?.call(state);
    await pumpEventQueue();
  }

  Future<void> close() async {
    await voice.dispose();
    await messages.close();
    await connection.close();
  }
}

Participant _p(String id, {bool host = false}) =>
    Participant(id: id, displayName: id, isHost: host);

void main() {
  setUpAll(
    () => registerFallbackValue(const SignalingMessage.ping(timestamp: 0)),
  );

  late _Rig rig;

  setUp(() => rig = _Rig());
  tearDown(() => rig.close());

  test('AC7: al volver con su mismo id rehace solo los enlaces caídos y '
      'conserva los vivos', () async {
    await rig.join();
    await rig.ice('peer_1', RTCIceConnectionState.RTCIceConnectionStateFailed);
    await rig.ice(
      'peer_2',
      RTCIceConnectionState.RTCIceConnectionStateConnected,
    );
    final host = rig.pc('peer_1');
    final ana = rig.pc('peer_2');
    await rig.drop();
    rig.sent.clear();

    await rig.send(
      SignalingMessage.welcome(
        peerId: 'peer_3',
        participants: [
          _p('peer_1', host: true),
          _p('peer_2'),
          _p('peer_3'),
          _p('peer_4'),
        ],
      ),
    );
    await pumpEventQueue();

    expect(host.closed, isTrue);
    expect(ana.closed, isFalse);
    expect(identical(rig.pc('peer_2'), ana), isTrue);
    expect(identical(rig.pc('peer_1'), host), isFalse);
    expect(rig.sentOf<SignalingOfferMessage>().map((o) => o.to).toSet(), {
      'peer_1',
      'peer_4',
    });
  });

  test('AC7: también rehace un enlace que está reconectando', () async {
    await rig.join();
    await rig.ice(
      'peer_1',
      RTCIceConnectionState.RTCIceConnectionStateDisconnected,
    );
    await rig.drop();
    rig.sent.clear();

    await rig.send(
      SignalingMessage.welcome(
        peerId: 'peer_3',
        participants: [_p('peer_1', host: true), _p('peer_2'), _p('peer_3')],
      ),
    );
    await pumpEventQueue();

    expect(rig.sentOf<SignalingOfferMessage>().map((o) => o.to).toList(), [
      'peer_1',
    ]);
  });

  test('AC7: una offer sobre un enlace negociado cierra el viejo y responde '
      'con uno nuevo', () async {
    await rig.join();
    await rig.send(
      const SignalingMessage.offer(from: 'peer_5', to: 'peer_3', sdp: 'a'),
    );
    final old = rig.pc('peer_5');
    rig.sent.clear();

    await rig.send(
      const SignalingMessage.offer(from: 'peer_5', to: 'peer_3', sdp: 'b'),
    );
    await pumpEventQueue();

    expect(old.closed, isTrue);
    expect(identical(rig.pc('peer_5'), old), isFalse);
    expect(rig.sentOf<SignalingAnswerMessage>().single.to, 'peer_5');
  });
}
