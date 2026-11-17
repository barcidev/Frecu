// AC2: CUANDO dos teléfonos se ofrecen enlace a la vez ENTONCES el de id menor descarta la offer que llega y espera su respuesta, el de id mayor cierra su oferta y responde a la del otro, y el enlace queda negociado con una sola conexión por lado.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:frecu/features/room/data/datasources/peer_connection_datasource.dart';
import 'package:frecu/features/room/data/datasources/signaling_client_datasource.dart';
import 'package:frecu/features/room/data/models/signaling_message.dart';
import 'package:mocktail/mocktail.dart';

class _MockSignaling extends Mock implements SignalingClientDataSource {}

class _FakeTransceiver extends Fake implements RTCRtpTransceiver {}

/// Conexión de mentira que, como la real, no acepta una offer remota
/// mientras tiene una oferta local sin respuesta.
class _FakePc extends Fake implements RTCPeerConnection {
  final List<String> calls = [];
  bool closed = false;
  bool _haveLocalOffer = false;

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
  Future<void> setLocalDescription(RTCSessionDescription description) async {
    _haveLocalOffer = description.type == 'offer';
    calls.add('setLocal:${description.type}');
  }

  @override
  Future<void> setRemoteDescription(RTCSessionDescription description) async {
    if (description.type == 'offer' && _haveLocalOffer) {
      throw StateError('offer in have-local-offer');
    }
    _haveLocalOffer = false;
    calls.add('setRemote:${description.type}');
  }

  @override
  Future<void> addCandidate(RTCIceCandidate candidate) async {}

  @override
  Future<RTCRtpTransceiver> addTransceiver({
    MediaStreamTrack? track,
    RTCRtpMediaType? kind,
    RTCRtpTransceiverInit? init,
  }) async => _FakeTransceiver();

  @override
  Future<void> close() async => closed = true;

  void ice(RTCIceConnectionState state) => onIceConnectionState?.call(state);
}

/// Un teléfono de la malla con su señalización y sus conexiones de mentira.
class _Phone {
  _Phone(this.id) {
    when(() => signaling.messages).thenAnswer((_) => messages.stream);
    when(() => signaling.send(any())).thenAnswer((invocation) {
      final msg = invocation.positionalArguments.first as SignalingMessage;
      sent.add(msg);
      wire?.messages.add(msg);
    });
    mesh = PeerConnectionDataSource(
      signalingClient: signaling,
      forceRelay: false,
      isAndroid: false,
      peerConnectionFactory: (_) async {
        final pc = _FakePc();
        pcs.add(pc);
        return pc;
      },
    )..attach(id);
    unawaited(mesh.prepareMedia(capture: false));
  }

  final String id;
  final signaling = _MockSignaling();
  final messages = StreamController<SignalingMessage>.broadcast();
  final sent = <SignalingMessage>[];
  final pcs = <_FakePc>[];
  late final PeerConnectionDataSource mesh;

  /// Teléfono que recibe lo que este envía.
  _Phone? wire;

  List<_FakePc> get open => pcs.where((pc) => !pc.closed).toList();

  Iterable<SignalingOfferMessage> get offers =>
      sent.whereType<SignalingOfferMessage>();

  Iterable<SignalingAnswerMessage> get answers =>
      sent.whereType<SignalingAnswerMessage>();

  Future<void> receive(SignalingMessage msg) async {
    messages.add(msg);
    await pumpEventQueue();
  }

  Future<void> close() async {
    await mesh.dispose();
    await messages.close();
  }
}

void main() {
  setUpAll(
    () => registerFallbackValue(const SignalingMessage.ping(timestamp: 0)),
  );

  group('AC2 · dos ofertas a la vez', () {
    test('AC2: el de id menor descarta la offer que choca y aplica la '
        'respuesta a la suya', () async {
      final phone = _Phone('peer_1');
      await phone.mesh.connectToPeer('peer_2');
      await pumpEventQueue();

      await phone.receive(
        const SignalingMessage.offer(from: 'peer_2', to: 'peer_1', sdp: 'o'),
      );
      expect(phone.answers, isEmpty);
      expect(phone.pcs, hasLength(1));
      expect(phone.pcs.single.closed, isFalse);

      await phone.receive(
        const SignalingMessage.answer(from: 'peer_2', to: 'peer_1', sdp: 'a'),
      );
      expect(phone.pcs.single.calls, ['setLocal:offer', 'setRemote:answer']);
      await phone.close();
    });

    test('AC2: el de id mayor cierra su oferta y responde a la del otro con '
        'un enlace nuevo', () async {
      final phone = _Phone('peer_2');
      await phone.mesh.connectToPeer('peer_1');
      await pumpEventQueue();
      final own = phone.pcs.single;

      await phone.receive(
        const SignalingMessage.offer(from: 'peer_1', to: 'peer_2', sdp: 'o'),
      );
      expect(own.closed, isTrue);
      expect(phone.open, hasLength(1));
      expect(phone.open.single.calls, ['setRemote:offer', 'setLocal:answer']);
      expect(phone.answers.map((a) => a.to), ['peer_1']);
      await phone.close();
    });

    test('AC2: dos teléfonos que se ofrecen a la vez terminan con un solo '
        'enlace negociado por lado', () async {
      final a = _Phone('peer_1');
      final b = _Phone('peer_2');
      a.wire = b;
      b.wire = a;

      unawaited(a.mesh.connectToPeer('peer_2'));
      unawaited(b.mesh.connectToPeer('peer_1'));
      await pumpEventQueue();
      await pumpEventQueue();

      expect(a.open, hasLength(1));
      expect(a.open.single.calls, ['setLocal:offer', 'setRemote:answer']);
      expect(b.open, hasLength(1));
      expect(b.open.single.calls, ['setRemote:offer', 'setLocal:answer']);
      expect(a.offers, hasLength(1));
      await a.close();
      await b.close();
    });
  });
}
