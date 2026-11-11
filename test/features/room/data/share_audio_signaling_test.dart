// AC6: CUANDO alguien empieza a compartir ENTONCES envía `share_audio` con `active: true`, y el anfitrión lo reparte a los demás con su id.
// AC7: CUANDO alguien comparte ENTONCES abre hacia cada persona un enlace aparte del de la voz, con `share_offer`, `share_answer` y `share_ice`, que el anfitrión enruta con el id del socket.
import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/room/data/datasources/signaling_client_datasource.dart';
import 'package:frecu/features/room/data/datasources/signaling_server_datasource.dart';
import 'package:frecu/features/room/data/models/signaling_message.dart';

/// Un participante conectado al servidor, con todo lo que recibe.
class _Peer {
  _Peer(this.client) {
    _sub = client.messages.listen(received.add);
  }

  final SignalingClientDataSource client;
  final List<SignalingMessage> received = [];
  late final StreamSubscription<SignalingMessage> _sub;
  String? id;

  Iterable<T> of<T extends SignalingMessage>() => received.whereType<T>();

  Future<void> close() async {
    await _sub.cancel();
    await client.dispose();
  }
}

void main() {
  group('JSON de los mensajes del audio compartido', () {
    Map<String, dynamic> wire(SignalingMessage message) =>
        jsonDecode(jsonEncode(message.toJson())) as Map<String, dynamic>;

    test('AC6: share_audio va con su tipo, peerId y active', () {
      const message = SignalingMessage.shareAudio(
        peerId: 'peer_2',
        active: true,
      );
      final json = wire(message);

      expect(json['type'], 'share_audio');
      expect(json['peerId'], 'peer_2');
      expect(json['active'], isTrue);
      expect(SignalingMessage.fromJson(json), message);
      expect(
        SignalingMessage.tryDecode(
          '{"type":"share_audio","peerId":"peer_3","active":false}',
        ),
        const SignalingMessage.shareAudio(peerId: 'peer_3', active: false),
      );
    });

    test('AC7: share_offer y share_answer tienen la forma de offer y answer '
        'con tipos propios', () {
      const offer = SignalingMessage.shareOffer(
        from: 'peer_1',
        to: 'peer_2',
        sdp: 'v=0',
      );
      const answer = SignalingMessage.shareAnswer(
        from: 'peer_2',
        to: 'peer_1',
        sdp: 'v=1',
      );

      expect(wire(offer), {
        'from': 'peer_1',
        'to': 'peer_2',
        'sdp': 'v=0',
        'type': 'share_offer',
      });
      expect(wire(answer)['type'], 'share_answer');
      expect(SignalingMessage.fromJson(wire(offer)), offer);
      expect(SignalingMessage.fromJson(wire(answer)), answer);
      expect(
        SignalingMessage.fromJson(wire(offer)),
        isNot(isA<SignalingOfferMessage>()),
      );
    });

    test('AC7: share_ice tiene la forma de ice con su tipo propio', () {
      const ice = SignalingMessage.shareIce(
        from: 'peer_1',
        to: 'peer_2',
        candidate: 'candidate:1 1 udp 1 10.0.0.2 5000 typ host',
        sdpMid: '0',
        sdpMLineIndex: 0,
      );
      final json = wire(ice);

      expect(json['type'], 'share_ice');
      expect(json['candidate'], 'candidate:1 1 udp 1 10.0.0.2 5000 typ host');
      expect(json['sdpMid'], '0');
      expect(json['sdpMLineIndex'], 0);
      expect(SignalingMessage.fromJson(json), ice);
      expect(
        SignalingMessage.fromJson({
          'type': 'share_ice',
          'from': 'peer_1',
          'to': 'peer_2',
          'candidate': 'c',
        }),
        const SignalingMessage.shareIce(
          from: 'peer_1',
          to: 'peer_2',
          candidate: 'c',
        ),
      );
    });
  });

  group('Enrutado del audio compartido en el anfitrión', () {
    late SignalingServerDataSource server;
    final peers = <_Peer>[];

    setUp(() => server = SignalingServerDataSource());

    tearDown(() async {
      for (final peer in peers) {
        await peer.close();
      }
      peers.clear();
      await server.dispose();
    });

    Future<void> start() => server.start(
      accessCode: '4821',
      roomName: 'Ruta 40',
      host: '127.0.0.1',
      port: 0,
    );

    Future<_Peer> connect() async {
      final peer = _Peer(SignalingClientDataSource());
      peers.add(peer);
      await peer.client.connect(Uri.parse('ws://127.0.0.1:${server.port}'));
      return peer;
    }

    Future<T> next<T extends SignalingMessage>(
      _Peer peer, {
      Duration limit = const Duration(seconds: 3),
    }) async {
      final deadline = DateTime.now().add(limit);
      while (DateTime.now().isBefore(deadline)) {
        final found = peer.of<T>();
        if (found.isNotEmpty) return found.last;
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      throw TimeoutException('No $T for ${peer.id}');
    }

    Future<_Peer> join(String name) async {
      final peer = await connect();
      peer.client.send(
        SignalingMessage.join(displayName: name, accessCode: '4821'),
      );
      final welcome = await next<SignalingWelcomeMessage>(peer);
      peer.id = welcome.peerId;
      return peer;
    }

    test(
      'AC6: share_audio llega a todos menos a quien lo envía, con su id',
      () async {
        await start();
        final ana = await join('Ana');
        final leo = await join('Leo');
        final sofi = await join('Sofi');

        leo.client.send(
          SignalingMessage.shareAudio(peerId: sofi.id!, active: true),
        );

        final toAna = await next<SignalingShareAudioMessage>(ana);
        expect(toAna.peerId, leo.id);
        expect(toAna.active, isTrue);
        expect((await next<SignalingShareAudioMessage>(sofi)).peerId, leo.id);
        await Future<void>.delayed(const Duration(milliseconds: 200));
        expect(leo.of<SignalingShareAudioMessage>(), isEmpty);
      },
    );

    test('AC7: share_offer, share_answer y share_ice van solo a su destino, '
        'con el id del socket como remitente y sin tocar la voz', () async {
      await start();
      final ana = await join('Ana');
      final leo = await join('Leo');
      final sofi = await join('Sofi');

      leo.client
        ..send(
          SignalingMessage.shareOffer(from: sofi.id!, to: ana.id!, sdp: 'o'),
        )
        ..send(
          SignalingMessage.shareAnswer(from: sofi.id!, to: ana.id!, sdp: 'a'),
        )
        ..send(
          SignalingMessage.shareIce(
            from: sofi.id!,
            to: ana.id!,
            candidate: 'c',
            sdpMid: '0',
            sdpMLineIndex: 0,
          ),
        );

      final offer = await next<SignalingShareOfferMessage>(ana);
      expect(offer.from, leo.id);
      expect(offer.to, ana.id);
      expect(offer.sdp, 'o');
      final answer = await next<SignalingShareAnswerMessage>(ana);
      expect(answer.from, leo.id);
      expect(answer.sdp, 'a');
      final ice = await next<SignalingShareIceMessage>(ana);
      expect(ice.from, leo.id);
      expect(ice.candidate, 'c');
      expect(ice.sdpMid, '0');
      expect(ice.sdpMLineIndex, 0);

      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(ana.of<SignalingOfferMessage>(), isEmpty);
      expect(ana.of<SignalingAnswerMessage>(), isEmpty);
      expect(ana.of<SignalingIceMessage>(), isEmpty);
      expect(sofi.of<SignalingShareOfferMessage>(), isEmpty);
      expect(sofi.of<SignalingShareIceMessage>(), isEmpty);
    });

    test(
      'AC7: antes del join no se enruta nada del audio compartido',
      () async {
        await start();
        final ana = await join('Ana');
        final stranger = await connect();

        stranger.client
          ..send(
            SignalingMessage.shareOffer(from: 'peer_9', to: ana.id!, sdp: 'x'),
          )
          ..send(
            SignalingMessage.shareIce(
              from: 'peer_9',
              to: ana.id!,
              candidate: 'c',
            ),
          )
          ..send(
            const SignalingMessage.shareAudio(peerId: 'peer_9', active: true),
          );
        await Future<void>.delayed(const Duration(milliseconds: 300));

        expect(ana.of<SignalingShareOfferMessage>(), isEmpty);
        expect(ana.of<SignalingShareIceMessage>(), isEmpty);
        expect(ana.of<SignalingShareAudioMessage>(), isEmpty);
      },
    );
  });
}
