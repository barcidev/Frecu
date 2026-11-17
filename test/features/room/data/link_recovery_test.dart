// AC1: CUANDO el enlace de voz con otra persona pasa a `failed`, o no conecta (ni vuelve de «reconectando») a tiempo, mientras las dos siguen en la frecu ENTONCES solo el lado de id menor lo rehace con una oferta nueva, tras una espera que crece en cada intento y hasta un tope de intentos; el otro lado no ofrece y responde con un enlace nuevo; al conectar se reinicia la cuenta, y si la persona sale no se reintenta.
// AC2: CUANDO dos teléfonos se ofrecen enlace a la vez ENTONCES el de id menor descarta la offer que llega y espera su respuesta, el de id mayor cierra su oferta y responde a la del otro, y el enlace queda negociado con una sola conexión por lado.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:frecu/features/room/data/datasources/peer_connection_datasource.dart';
import 'package:frecu/features/room/data/datasources/signaling_client_datasource.dart';
import 'package:frecu/features/room/data/models/signaling_message.dart';
import 'package:frecu/features/room/domain/entities/participant.dart';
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
  _Phone(
    this.id, {
    Duration linkWaitLimit = const Duration(seconds: 15),
    List<Duration> relinkDelays = const [
      Duration(milliseconds: 20),
      Duration(milliseconds: 40),
    ],
  }) {
    when(() => signaling.messages).thenAnswer((_) => messages.stream);
    when(() => signaling.send(any())).thenAnswer((invocation) {
      final msg = invocation.positionalArguments.first as SignalingMessage;
      sent.add(msg);
      wire?.messages.add(msg);
    });
    mesh = PeerConnectionDataSource(
      signalingClient: signaling,
      linkWaitLimit: linkWaitLimit,
      relinkDelays: relinkDelays,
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

Future<void> _wait(int ms) => Future<void>.delayed(Duration(milliseconds: ms));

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

  group('AC1 · rehacer el enlace caído', () {
    test('AC1: el de id menor rehace el enlace fallido con una oferta nueva, '
        'con espera creciente y hasta el tope', () async {
      final phone = _Phone('peer_1');
      await phone.mesh.connectToPeer('peer_2');
      await pumpEventQueue();
      expect(phone.offers, hasLength(1));

      phone.pcs.last.ice(RTCIceConnectionState.RTCIceConnectionStateFailed);
      expect(phone.mesh.links, {'peer_2': PeerConnectionState.disconnected});
      await _wait(5);
      expect(phone.offers, hasLength(1));
      await _wait(30);
      expect(phone.pcs.first.closed, isTrue);
      expect(phone.pcs, hasLength(2));
      expect(phone.offers.map((o) => o.to), ['peer_2', 'peer_2']);

      // La segunda espera es mayor que la primera.
      phone.pcs.last.ice(RTCIceConnectionState.RTCIceConnectionStateFailed);
      await _wait(25);
      expect(phone.offers, hasLength(2));
      await _wait(40);
      expect(phone.offers, hasLength(3));

      // Tope: dos intentos.
      phone.pcs.last.ice(RTCIceConnectionState.RTCIceConnectionStateFailed);
      await _wait(120);
      expect(phone.offers, hasLength(3));
      expect(phone.mesh.links, {'peer_2': PeerConnectionState.disconnected});
      await phone.close();
    });

    test('AC1: conectar reinicia la cuenta de intentos', () async {
      final phone = _Phone(
        'peer_1',
        relinkDelays: const [
          Duration(milliseconds: 20),
          Duration(milliseconds: 300),
        ],
      );
      await phone.mesh.connectToPeer('peer_2');
      await pumpEventQueue();

      phone.pcs.last.ice(RTCIceConnectionState.RTCIceConnectionStateFailed);
      await _wait(40);
      expect(phone.offers, hasLength(2));

      phone.pcs.last
        ..ice(RTCIceConnectionState.RTCIceConnectionStateConnected)
        ..ice(RTCIceConnectionState.RTCIceConnectionStateFailed);
      await _wait(40);
      expect(phone.offers, hasLength(3));
      await phone.close();
    });

    test(
      'AC1: un enlace que no vuelve de reconectando a tiempo se rehace',
      () async {
        final phone = _Phone(
          'peer_1',
          linkWaitLimit: const Duration(milliseconds: 30),
        );
        await phone.mesh.connectToPeer('peer_2');
        await pumpEventQueue();
        phone.pcs.last
          ..ice(RTCIceConnectionState.RTCIceConnectionStateConnected)
          ..ice(RTCIceConnectionState.RTCIceConnectionStateDisconnected);
        expect(phone.mesh.links, {'peer_2': PeerConnectionState.reconnecting});

        await _wait(80);
        expect(phone.pcs.first.closed, isTrue);
        expect(phone.offers, hasLength(2));
        await phone.close();
      },
    );

    test('AC1: el de id mayor no ofrece y responde con un enlace nuevo a la '
        'oferta del otro', () async {
      final phone = _Phone('peer_2');
      await phone.receive(
        const SignalingMessage.offer(from: 'peer_1', to: 'peer_2', sdp: 'o'),
      );
      final first = phone.pcs.single
        ..ice(RTCIceConnectionState.RTCIceConnectionStateFailed);
      await _wait(100);
      expect(phone.offers, isEmpty);
      expect(phone.pcs, hasLength(1));

      await phone.receive(
        const SignalingMessage.offer(from: 'peer_1', to: 'peer_2', sdp: 'o2'),
      );
      expect(first.closed, isTrue);
      expect(phone.open.single.calls, ['setRemote:offer', 'setLocal:answer']);
      expect(phone.answers, hasLength(2));
      await phone.close();
    });

    test('AC1: si la persona sale no se reintenta', () async {
      final phone = _Phone('peer_1');
      await phone.mesh.connectToPeer('peer_2');
      await pumpEventQueue();
      phone.pcs.last.ice(RTCIceConnectionState.RTCIceConnectionStateFailed);

      await phone.receive(const SignalingMessage.peerLeft(peerId: 'peer_2'));
      await _wait(100);
      expect(phone.offers, hasLength(1));
      expect(phone.pcs, hasLength(1));
      expect(phone.mesh.links, isEmpty);
      await phone.close();
    });
  });
}
