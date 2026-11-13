// AC1: CUANDO se crea una oferta o una respuesta con Opus ENTONCES la descripción local y la que se envía llevan en el `a=fmtp` de Opus `maxaveragebitrate=48000`, `maxplaybackrate=48000`, `useinbandfec=1`, `stereo=0` y `usedtx=1`, conservan los demás parámetros y no cambian otros códecs ni los saltos de línea.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:frecu/features/room/data/datasources/peer_connection_datasource.dart';
import 'package:frecu/features/room/data/datasources/signaling_client_datasource.dart';
import 'package:frecu/features/room/data/models/signaling_message.dart';
import 'package:mocktail/mocktail.dart';

class _MockSignaling extends Mock implements SignalingClientDataSource {}

class _MockPeerConnection extends Mock implements RTCPeerConnection {}

class _MockStream extends Mock implements MediaStream {}

class _MockTrack extends Mock implements MediaStreamTrack {}

class _MockSender extends Mock implements RTCRtpSender {}

class _FakeTrack extends Fake implements MediaStreamTrack {}

class _FakeStream extends Fake implements MediaStream {}

String _sdp(String type) => [
  'v=0',
  'o=- 4611 2 IN IP4 127.0.0.1',
  's=-',
  't=0 0',
  'm=audio 9 UDP/TLS/RTP/SAVPF 111 0',
  'c=IN IP4 0.0.0.0',
  'a=$type',
  'a=rtpmap:111 opus/48000/2',
  'a=fmtp:111 minptime=10;useinbandfec=1',
  'a=rtpmap:0 PCMU/8000',
  '',
].join('\r\n');

const _added =
    'maxaveragebitrate=48000;maxplaybackrate=48000;stereo=0;usedtx=1';

String _tuned(String type) => [
  'v=0',
  'o=- 4611 2 IN IP4 127.0.0.1',
  's=-',
  't=0 0',
  'm=audio 9 UDP/TLS/RTP/SAVPF 111 0',
  'c=IN IP4 0.0.0.0',
  'a=$type',
  'a=rtpmap:111 opus/48000/2',
  'a=fmtp:111 minptime=10;useinbandfec=1;$_added',
  'a=rtpmap:0 PCMU/8000',
  '',
].join('\r\n');

void main() {
  setUpAll(() {
    registerFallbackValue(const SignalingMessage.ping(timestamp: 0));
    registerFallbackValue(RTCSessionDescription('sdp', 'offer'));
    registerFallbackValue(RTCIceCandidate('candidate', '0', 0));
    registerFallbackValue(_FakeTrack());
    registerFallbackValue(_FakeStream());
  });

  late _MockSignaling signaling;
  late StreamController<SignalingMessage> incoming;
  late List<SignalingMessage> sent;
  late List<RTCSessionDescription> localDescriptions;

  setUp(() {
    signaling = _MockSignaling();
    incoming = StreamController<SignalingMessage>.broadcast();
    sent = [];
    localDescriptions = [];
    when(() => signaling.messages).thenAnswer((_) => incoming.stream);
    when(() => signaling.send(any())).thenAnswer((invocation) {
      sent.add(invocation.positionalArguments[0] as SignalingMessage);
    });
  });

  tearDown(() => incoming.close());

  PeerConnectionDataSource dataSource() {
    final track = _MockTrack();
    when(() => track.enabled).thenReturn(false);
    when(track.stop).thenAnswer((_) async {});
    final stream = _MockStream();
    when(stream.getTracks).thenReturn([track]);
    when(stream.getAudioTracks).thenReturn([track]);
    when(stream.dispose).thenAnswer((_) async {});

    return PeerConnectionDataSource(
      signalingClient: signaling,
      peerConnectionFactory: (_) async {
        final pc = _MockPeerConnection();
        when(() => pc.addTrack(any(), any()))
            .thenAnswer((_) async => _MockSender());
        when(() => pc.createOffer(any()))
            .thenAnswer((_) async => RTCSessionDescription(_sdp('o'), 'offer'));
        when(
          () => pc.createAnswer(any()),
        ).thenAnswer((_) async => RTCSessionDescription(_sdp('a'), 'answer'));
        when(() => pc.setLocalDescription(any()))
            .thenAnswer((invocation) async {
              localDescriptions.add(
                invocation.positionalArguments[0] as RTCSessionDescription,
              );
            });
        when(() => pc.setRemoteDescription(any())).thenAnswer((_) async {});
        when(() => pc.addCandidate(any())).thenAnswer((_) async {});
        when(pc.close).thenAnswer((_) async {});
        return pc;
      },
      userMediaFactory: (_) async => stream,
    );
  }

  test(
    'AC1: la oferta local y la enviada llevan el fmtp de voz de Opus',
    () async {
      final ds = dataSource()..attach('peer_local');
      await ds.prepareMedia(capture: true);

      await ds.connectToPeer('peer_2');

      expect(localDescriptions.single.type, 'offer');
      expect(localDescriptions.single.sdp, _tuned('o'));
      final offer = sent.whereType<SignalingOfferMessage>().single;
      expect(offer.sdp, _tuned('o'));
    },
  );

  test(
    'AC1: la respuesta local y la enviada llevan el fmtp de voz de Opus',
    () async {
      final ds = dataSource()..attach('peer_local');
      await ds.prepareMedia(capture: true);

      incoming.add(
        SignalingMessage.offer(
          from: 'peer_2',
          to: 'peer_local',
          sdp: _sdp('r'),
        ),
      );
      await pumpEventQueue();

      expect(localDescriptions.single.type, 'answer');
      expect(localDescriptions.single.sdp, _tuned('a'));
      final answer = sent.whereType<SignalingAnswerMessage>().single;
      expect(answer.sdp, _tuned('a'));
    },
  );
}
