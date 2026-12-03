// AC8: CUANDO se sale de una frecu con `getUserMedia` pendiente y se entra a otra ENTONCES los enlaces de la nueva esperan a su propio micrófono (prueba con medios que tardan).
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:frecu/features/room/data/datasources/peer_connection_datasource.dart';
import 'package:frecu/features/room/data/datasources/signaling_client_datasource.dart';
import 'package:frecu/features/room/data/models/signaling_message.dart';
import 'package:mocktail/mocktail.dart';

class _MockSignaling extends Mock implements SignalingClientDataSource {}

class _FakeTrack extends Fake implements MediaStreamTrack {
  @override
  bool enabled = true;

  bool stopped = false;

  @override
  Future<void> stop() async => stopped = true;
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

class _FakeTransceiver extends Fake implements RTCRtpTransceiver {}

/// Enlace que recuerda qué medios se le pusieron.
class _FakePc extends Fake implements RTCPeerConnection {
  final List<MediaStreamTrack> tracks = [];
  bool listenOnly = false;

  @override
  dynamic Function(RTCIceCandidate candidate)? onIceCandidate;

  @override
  dynamic Function(RTCIceConnectionState state)? onIceConnectionState;

  @override
  Future<RTCSessionDescription> createOffer([
    Map<String, dynamic> constraints = const {},
  ]) async => RTCSessionDescription('offer-sdp', 'offer');

  @override
  Future<void> setLocalDescription(RTCSessionDescription description) async {}

  @override
  Future<RTCRtpSender> addTrack(
    MediaStreamTrack track, [
    MediaStream? stream,
  ]) async {
    tracks.add(track);
    return _FakeSender();
  }

  @override
  Future<RTCRtpTransceiver> addTransceiver({
    MediaStreamTrack? track,
    RTCRtpMediaType? kind,
    RTCRtpTransceiverInit? init,
  }) async {
    listenOnly = true;
    return _FakeTransceiver();
  }

  @override
  Future<void> close() async {}
}

void main() {
  setUpAll(
    () => registerFallbackValue(const SignalingMessage.ping(timestamp: 0)),
  );

  late _MockSignaling signaling;
  late StreamController<SignalingMessage> messages;
  late List<Completer<MediaStream>> microphones;
  late List<_FakePc> pcs;
  late PeerConnectionDataSource peers;

  setUp(() {
    signaling = _MockSignaling();
    messages = StreamController<SignalingMessage>.broadcast();
    microphones = [];
    pcs = [];
    when(() => signaling.messages).thenAnswer((_) => messages.stream);
    when(() => signaling.send(any())).thenReturn(null);
    peers = PeerConnectionDataSource(
      signalingClient: signaling,
      peerConnectionFactory: (_) async {
        final pc = _FakePc();
        pcs.add(pc);
        return pc;
      },
      // Cada frecu pide su micrófono y tarda lo que la prueba decida.
      userMediaFactory: (_) {
        final microphone = Completer<MediaStream>();
        microphones.add(microphone);
        return microphone.future;
      },
    );
  });

  tearDown(() async {
    await peers.dispose();
    await messages.close();
  });

  test('AC8: el micrófono tardío de la frecu anterior no suelta la espera de '
      'los enlaces de la nueva', () async {
    peers.attach('peer_a');
    unawaited(peers.prepareMedia(capture: true));
    await pumpEventQueue();

    // Se sale con `getUserMedia` pendiente y se entra a otra frecu.
    await peers.reset();
    peers.attach('peer_b');
    unawaited(peers.prepareMedia(capture: true));
    final linking = peers.connectToPeer('peer_c');
    await pumpEventQueue();
    expect(microphones, hasLength(2));

    // Llega el micrófono de la frecu anterior: se suelta y no cuenta.
    final late = _FakeStream();
    microphones.first.complete(late);
    await pumpEventQueue();

    expect(late.track.stopped, isTrue);
    expect(pcs, isEmpty, reason: 'el enlace espera al micrófono de su frecu');

    final own = _FakeStream();
    microphones.last.complete(own);
    await linking;

    expect(pcs, hasLength(1));
    expect(pcs.single.tracks, [own.track]);
    expect(pcs.single.listenOnly, isFalse);
  });

  test('AC8: sin frecu anterior el enlace sigue esperando a su micrófono y '
      'lo lleva', () async {
    peers.attach('peer_b');
    unawaited(peers.prepareMedia(capture: true));
    final linking = peers.connectToPeer('peer_c');
    await pumpEventQueue();
    expect(pcs, isEmpty);

    final own = _FakeStream();
    microphones.single.complete(own);
    await linking;

    expect(pcs.single.tracks, [own.track]);
  });
}
