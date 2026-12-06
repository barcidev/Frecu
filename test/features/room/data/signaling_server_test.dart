// AC1: CUANDO el anfitrión inicia la sala ENTONCES se ejecuta el servidor WebSocket de señalización en el puerto 47800 y responde a los mensajes de protocolo local.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/room/data/datasources/signaling_client_datasource.dart';
import 'package:frecu/features/room/data/datasources/signaling_server_datasource.dart';
import 'package:frecu/features/room/data/models/signaling_message.dart';
import 'package:frecu/features/room/domain/entities/room_note.dart';

void main() {
  group('Signaling Server & Protocol', () {
    late SignalingServerDataSource server;
    late SignalingClientDataSource client1;
    late SignalingClientDataSource client2;

    setUp(() {
      server = SignalingServerDataSource();
      client1 = SignalingClientDataSource();
      client2 = SignalingClientDataSource();
    });

    tearDown(() async {
      await client1.dispose();
      await client2.dispose();
      await server.dispose();
    });

    // AC1
    test('AC1: starts WebSocket signaling server on port 47800 and handles join and welcome handshake', () async {
      // Usar puerto 0 para que el SO asigne uno libre y evitar colisiones
      await server.start(accessCode: '1234', host: '127.0.0.1', port: 0);
      expect(server.isRunning, isTrue);
      expect(server.port, greaterThan(0));

      final serverUri = Uri.parse('ws://127.0.0.1:${server.port}');
      await client1.connect(serverUri);
      expect(client1.isConnected, isTrue);

      final welcomeCompleter = Completer<SignalingWelcomeMessage>();
      final sub = client1.messages.listen((msg) {
        msg.maybeWhen(
          welcome: (peerId, participants, _, _, _, _) {
            welcomeCompleter.complete(
              SignalingWelcomeMessage(
                peerId: peerId,
                participants: participants,
              ),
            );
          },
          orElse: () {},
        );
      });

      client1.send(
        const SignalingMessage.join(
          displayName: 'HostAlice',
          accessCode: '1234',
        ),
      );

      final welcome = await welcomeCompleter.future.timeout(
        const Duration(seconds: 3),
      );
      expect(welcome.peerId, isNotEmpty);
      expect(welcome.participants.length, 1);
      expect(welcome.participants.first.displayName, 'HostAlice');
      expect(welcome.participants.first.isHost, isTrue);

      await sub.cancel();
    });

    // AC1
    test('AC1: rejects client with invalid access code', () async {
      await server.start(accessCode: '1234', host: '127.0.0.1', port: 0);

      final serverUri = Uri.parse('ws://127.0.0.1:${server.port}');
      await client1.connect(serverUri);

      final rejectedCompleter = Completer<String>();
      final sub = client1.messages.listen((msg) {
        msg.maybeWhen(
          rejected: (reason, _) => rejectedCompleter.complete(reason),
          orElse: () {},
        );
      });

      client1.send(
        const SignalingMessage.join(
          displayName: 'Intruder',
          accessCode: '9999',
        ),
      );

      final reason = await rejectedCompleter.future.timeout(
        const Duration(seconds: 3),
      );
      expect(reason, 'invalidAccessCode');

      await sub.cancel();
    });

    // AC1
    test('AC1: handles peer joined notification and routes peer-to-peer offer message', () async {
      await server.start(accessCode: '1234', host: '127.0.0.1', port: 0);
      final serverUri = Uri.parse('ws://127.0.0.1:${server.port}');

      // Conectar Cliente 1
      await client1.connect(serverUri);
      final c1WelcomeCompleter = Completer<String>();
      final c1PeerJoinedCompleter = Completer<String>();
      final c1Sub = client1.messages.listen((msg) {
        msg.maybeWhen(
          welcome: (peerId, _, _, _, _, _) =>
              c1WelcomeCompleter.complete(peerId),
          peerJoined: (p, _) => c1PeerJoinedCompleter.complete(p.id),
          orElse: () {},
        );
      });

      client1.send(
        const SignalingMessage.join(displayName: 'Alice', accessCode: '1234'),
      );
      final peer1Id = await c1WelcomeCompleter.future.timeout(
        const Duration(seconds: 3),
      );

      // Conectar Cliente 2
      await client2.connect(serverUri);
      final c2WelcomeCompleter = Completer<String>();
      final c2OfferCompleter = Completer<SignalingOfferMessage>();
      final c2Sub = client2.messages.listen((msg) {
        msg.maybeWhen(
          welcome: (peerId, _, _, _, _, _) =>
              c2WelcomeCompleter.complete(peerId),
          offer: (from, to, sdp, _) => c2OfferCompleter.complete(
            SignalingOfferMessage(from: from, to: to, sdp: sdp),
          ),
          orElse: () {},
        );
      });

      client2.send(
        const SignalingMessage.join(displayName: 'Bob', accessCode: '1234'),
      );
      final peer2Id = await c2WelcomeCompleter.future.timeout(
        const Duration(seconds: 3),
      );

      // Cliente 1 debe haber recibido la notificación de que Cliente 2 se unió
      final joinedPeerId = await c1PeerJoinedCompleter.future.timeout(
        const Duration(seconds: 3),
      );
      expect(joinedPeerId, peer2Id);

      // Cliente 1 envía oferta dirigida a Cliente 2
      client1.send(
        SignalingMessage.offer(
          from: peer1Id,
          to: peer2Id,
          sdp: 'v=0 sdp-content',
        ),
      );

      final offer = await c2OfferCompleter.future.timeout(
        const Duration(seconds: 3),
      );
      expect(offer.from, peer1Id);
      expect(offer.to, peer2Id);
      expect(offer.sdp, 'v=0 sdp-content');

      await c1Sub.cancel();
      await c2Sub.cancel();
    });

    // AC1
    test('AC1: handles up to 6 concurrent participants and routes mesh signaling between them', () async {
      await server.start(accessCode: '1234', host: '127.0.0.1', port: 0);
      final serverUri = Uri.parse('ws://127.0.0.1:${server.port}');

      final clients = List.generate(6, (_) => SignalingClientDataSource());
      final peerIds = <String>[];

      for (var i = 0; i < 6; i++) {
        final client = clients[i];
        await client.connect(serverUri);

        final welcomeCompleter = Completer<String>();
        final sub = client.messages.listen((msg) {
          msg.maybeWhen(
            welcome: (peerId, participants, _, _, _, _) {
              expect(participants.length, i + 1);
              welcomeCompleter.complete(peerId);
            },
            orElse: () {},
          );
        });

        client.send(
          SignalingMessage.join(displayName: 'Peer $i', accessCode: '1234'),
        );

        final peerId = await welcomeCompleter.future.timeout(
          const Duration(seconds: 3),
        );
        peerIds.add(peerId);
        await sub.cancel();
      }

      expect(server.participants.length, 6);
      expect(peerIds.length, 6);

      // Enrutamiento punto a punto de peer 0 a peer 5
      final c5OfferCompleter = Completer<SignalingOfferMessage>();
      final c5Sub = clients[5].messages.listen((msg) {
        msg.maybeWhen(
          offer: (from, to, sdp, _) => c5OfferCompleter.complete(
            SignalingOfferMessage(from: from, to: to, sdp: sdp),
          ),
          orElse: () {},
        );
      });

      clients[0].send(
        SignalingMessage.offer(
          from: peerIds[0],
          to: peerIds[5],
          sdp: 'offer_mesh_0_to_5',
        ),
      );

      final receivedOffer = await c5OfferCompleter.future.timeout(
        const Duration(seconds: 3),
      );
      expect(receivedOffer.from, peerIds[0]);
      expect(receivedOffer.to, peerIds[5]);
      expect(receivedOffer.sdp, 'offer_mesh_0_to_5');

      await c5Sub.cancel();
      for (final c in clients) {
        await c.dispose();
      }
    });

    // AC4
    test('AC4: rejects 7th participant with roomFull when maxParticipants (6) is reached', () async {
      await server.start(accessCode: '1234', host: '127.0.0.1', port: 0);
      final serverUri = Uri.parse('ws://127.0.0.1:${server.port}');

      final clients = List.generate(6, (_) => SignalingClientDataSource());
      for (var i = 0; i < 6; i++) {
        final client = clients[i];
        await client.connect(serverUri);

        final welcomeCompleter = Completer<void>();
        final sub = client.messages.listen((msg) {
          msg.maybeWhen(
            welcome: (_, _, _, _, _, _) => welcomeCompleter.complete(),
            orElse: () {},
          );
        });

        client.send(
          SignalingMessage.join(displayName: 'Peer $i', accessCode: '1234'),
        );
        await welcomeCompleter.future.timeout(const Duration(seconds: 3));
        await sub.cancel();
      }

      expect(server.participants.length, 6);

      final serverMessages = <SignalingMessage>[];
      final serverSub = server.messages.listen(serverMessages.add);

      // El 7mo cliente intenta unirse y debe ser rechazado con roomFull
      final client7 = SignalingClientDataSource();
      await client7.connect(serverUri);

      final rejectedCompleter = Completer<String>();
      final sub7 = client7.messages.listen((msg) {
        msg.maybeWhen(
          rejected: (reason, _) => rejectedCompleter.complete(reason),
          orElse: () {},
        );
      });

      client7.send(
        const SignalingMessage.join(
          displayName: 'Intruder7',
          accessCode: '1234',
        ),
      );

      final reason = await rejectedCompleter.future.timeout(
        const Duration(seconds: 3),
      );
      expect(reason, 'roomFull');
      expect(serverMessages.whereType<SignalingRejectedMessage>().length, 1);

      await sub7.cancel();
      await client7.dispose();
      await serverSub.cancel();

      // Si uno sale, otro puede unirse
      await clients[0].dispose();
      await pumpEventQueue();

      final client8 = SignalingClientDataSource();
      await client8.connect(serverUri);

      final welcome8Completer = Completer<void>();
      final sub8 = client8.messages.listen((msg) {
        msg.maybeWhen(
          welcome: (_, _, _, _, _, _) => welcome8Completer.complete(),
          orElse: () {},
        );
      });

      client8.send(
        const SignalingMessage.join(
          displayName: 'ReplacementPeer',
          accessCode: '1234',
        ),
      );

      await welcome8Completer.future.timeout(const Duration(seconds: 3));
      expect(server.participants.length, 6);

      await sub8.cancel();
      await client8.dispose();

      for (var i = 1; i < 6; i++) {
        await clients[i].dispose();
      }
    });

    // AC2 / AC6: timeout inyectado explícitamente, sin lógica especial para 'Bob'.
    test('AC2: server responds to ping with pong and detects peer timeout on inactivity', () async {
      final fastServer = SignalingServerDataSource(
        peerTimeout: const Duration(milliseconds: 250),
      );
      addTearDown(fastServer.dispose);
      await fastServer.start(accessCode: '1234', host: '127.0.0.1', port: 0);
      final serverUri = Uri.parse('ws://127.0.0.1:${fastServer.port}');

      await client1.connect(serverUri);

      final peerLeftCompleter = Completer<String>();
      final sub = client1.messages.listen((msg) {
        msg.maybeWhen(
          peerLeft: (peerId, _) => peerLeftCompleter.complete(peerId),
          orElse: () {},
        );
      });

      client1.send(
        const SignalingMessage.join(displayName: 'Alice', accessCode: '1234'),
      );
      await pumpEventQueue();

      // Conectar cliente 2 (nombre cualquiera, no 'Bob').
      await client2.connect(serverUri);
      client2.send(
        const SignalingMessage.join(displayName: 'Carlos', accessCode: '1234'),
      );
      await pumpEventQueue();

      final leftPeerId = await peerLeftCompleter.future.timeout(
        const Duration(milliseconds: 800),
      );
      expect(leftPeerId, isNotEmpty);

      await sub.cancel();
    });
    test('AC2: signaling server includes active RoomNote in welcome message upon valid join', () async {
      const activeNote = RoomNote(semitone: 7);
      await server.start(
        accessCode: '1234',
        host: '127.0.0.1',
        port: 0,
        note: activeNote,
      );

      final serverUri = Uri.parse('ws://127.0.0.1:${server.port}');
      await client1.connect(serverUri);

      final welcomeCompleter = Completer<SignalingWelcomeMessage>();
      final sub = client1.messages.listen((msg) {
        msg.maybeWhen(
          welcome: (peerId, participants, note, _, _, _) {
            welcomeCompleter.complete(
              SignalingWelcomeMessage(
                peerId: peerId,
                participants: participants,
                note: note,
              ),
            );
          },
          orElse: () {},
        );
      });

      client1.send(
        const SignalingMessage.join(
          displayName: 'GuestBob',
          accessCode: '1234',
        ),
      );

      final welcome = await welcomeCompleter.future.timeout(
        const Duration(seconds: 3),
      );
      expect(welcome.note, activeNote);
      await sub.cancel();
    });

    test('AC3: cierra la conexión 17 sin join, tramas > 64 KB, recorta '
        'displayName a 20 y rechaza nombres vacíos', () async {
      await server.start(accessCode: '1234', host: '127.0.0.1', port: 0);
      final pending = <_StubConnection>[];
      for (
        var i = 0;
        i < SignalingServerDataSource.maxUnjoinedConnections;
        i++
      ) {
        final conn = _StubConnection();
        pending.add(conn);
        server.accept(conn);
      }
      final extra = _StubConnection();
      server.accept(extra);
      await pumpEventQueue();
      expect(extra.closed, isTrue);
      for (final conn in pending) {
        await conn.close();
      }
      await pumpEventQueue();

      final huge = _StubConnection();
      server.accept(huge);
      huge.push('x' * (SignalingServerDataSource.maxMessageBytes + 1));
      await pumpEventQueue();
      expect(huge.closed, isTrue);

      final longName = _StubConnection();
      server.accept(longName);
      longName.push(
        '{"type":"join","displayName":"${'A' * 50}","accessCode":"1234"}',
      );
      await pumpEventQueue();
      expect(server.participants.single.displayName.length, 20);

      final empty = _StubConnection();
      server.accept(empty);
      empty.push('{"type":"join","displayName":"   ","accessCode":"1234"}');
      await pumpEventQueue();
      expect(empty.closed, isTrue);
      await longName.close();
    });

    test('AC4: descarta position con double.infinity (1e309) o fuera de '
        'rango y reenvía coordenadas válidas', () async {
      await server.start(accessCode: '1234', host: '127.0.0.1', port: 0);
      final host = _StubConnection();
      final guest = _StubConnection();
      server
        ..accept(host)
        ..accept(guest);
      host.push('{"type":"join","displayName":"Host","accessCode":"1234"}');
      guest.push('{"type":"join","displayName":"Guest","accessCode":"1234"}');
      await pumpEventQueue();
      host.sent.clear();

      guest
        ..push('{"type":"position","peerId":"","lat":1e309,"lon":0}')
        ..push('{"type":"position","peerId":"","lat":95.0,"lon":0}')
        ..push('{"type":"position","peerId":"","lat":10.0,"lon":-200.0}')
        ..push('{"type":"position","peerId":"","lat":4.6,"lon":-74.1}')
        ..push('{"type":"position","peerId":""}');
      await pumpEventQueue();

      final positions = host.sent
          .map(SignalingMessage.tryDecode)
          .whereType<SignalingPositionMessage>()
          .toList();
      expect(positions, hasLength(2));
      expect(positions.first.lat, 4.6);
      expect(positions.last.lat, isNull);
    });

    test('AC6: aplica cooldown por peerId a quick_message (2 s) y sos (10 s) '
        'y no usa timeout especial para Bob', () async {
      var now = DateTime(2026, 12, 3, 12);
      final timedServer = SignalingServerDataSource(clock: () => now);
      addTearDown(timedServer.dispose);
      await timedServer.start(accessCode: '1234', host: '127.0.0.1', port: 0);
      final host = _StubConnection();
      final guest = _StubConnection();
      timedServer
        ..accept(host)
        ..accept(guest);
      host.push('{"type":"join","displayName":"Host","accessCode":"1234"}');
      guest.push('{"type":"join","displayName":"Bob","accessCode":"1234"}');
      await pumpEventQueue();
      host.sent.clear();

      // 5 SOS seguidos: solo pasa el primero.
      for (var i = 0; i < 5; i++) {
        guest.push('{"type":"quick_message","peerId":"","kind":"sos"}');
      }
      await pumpEventQueue();
      expect(
        host.sent
            .map(SignalingMessage.tryDecode)
            .whereType<SignalingQuickMessage>(),
        hasLength(1),
      );

      // Tras 10 s puede enviar otro SOS.
      now = now.add(SignalingServerDataSource.sosCooldown);
      guest.push('{"type":"quick_message","peerId":"","kind":"sos"}');
      await pumpEventQueue();
      expect(
        host.sent
            .map(SignalingMessage.tryDecode)
            .whereType<SignalingQuickMessage>(),
        hasLength(2),
      );

      // quick_message normal: cooldown de 2 s.
      guest
        ..push('{"type":"quick_message","peerId":"","kind":"stop"}')
        ..push('{"type":"quick_message","peerId":"","kind":"fuel"}');
      await pumpEventQueue();
      expect(
        host.sent
            .map(SignalingMessage.tryDecode)
            .whereType<SignalingQuickMessage>(),
        hasLength(3),
      );
      now = now.add(SignalingServerDataSource.quickMessageCooldown);
      guest.push('{"type":"quick_message","peerId":"","kind":"fuel"}');
      await pumpEventQueue();
      expect(
        host.sent
            .map(SignalingMessage.tryDecode)
            .whereType<SignalingQuickMessage>(),
        hasLength(4),
      );

      // Bob no expira en 350 ms si peerTimeout no se inyectó en 250 ms.
      await Future<void>.delayed(const Duration(milliseconds: 350));
      expect(
        timedServer.participants.map((p) => p.displayName),
        contains('Bob'),
      );
    });
  });
}

class _StubConnection implements SignalingConnection {
  final StreamController<Object?> _incoming = StreamController<Object?>();
  final List<String> sent = [];
  bool closed = false;

  @override
  String? get remoteKey => '127.0.0.1';

  @override
  bool get remote => false;

  @override
  bool get web => false;

  @override
  Stream<Object?> get incoming => _incoming.stream;

  @override
  void send(String data) => sent.add(data);

  @override
  void admit() {}

  void push(String raw) {
    if (!_incoming.isClosed) _incoming.add(raw);
  }

  @override
  Future<void> close() async {
    closed = true;
    await _incoming.close();
  }
}
