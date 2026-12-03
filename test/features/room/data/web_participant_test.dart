// AC1: CUANDO llega un `join` con `client: "web"` ENTONCES el anfitrión lo admite con las mismas reglas que a cualquiera (código, versión, tope de 6) y su participante lleva `web: true` en `welcome`, `peer_joined` y la lista de participantes; un `join` sin `client` entra igual que hoy, con `web: false`.
// AC2: CUANDO un participante web está en la frecu ENTONCES no aparece en los `members` de `room_state` (ni en «¿Quién lleva la frecu?», ni en el plan de caída, ni en «si no vuelve, X toma la frecu») y `handOver` hacia él se niega.
import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/room/data/datasources/room_succession.dart';
import 'package:frecu/features/room/data/datasources/signaling_server_datasource.dart';
import 'package:frecu/features/room/data/models/signaling_message.dart';
import 'package:frecu/features/room/domain/entities/room_reach.dart';

/// Conexión de mentira con el servidor: lo que manda el participante entra
/// por [say] y lo que recibe queda en [received].
class _FakeConnection implements SignalingConnection {
  _FakeConnection({required this.remote, this.remoteKey, this.web = false});

  final StreamController<Object?> _incoming = StreamController<Object?>();
  final List<SignalingMessage> received = [];
  final List<Map<String, dynamic>> rawReceived = [];
  bool closed = false;
  bool admitted = false;

  @override
  final bool remote;

  @override
  final bool web;

  @override
  final String? remoteKey;

  @override
  Stream<Object?> get incoming => _incoming.stream;

  @override
  void send(String data) {
    final decoded = jsonDecode(data);
    if (decoded is Map<String, dynamic>) rawReceived.add(decoded);
    final message = SignalingMessage.tryDecode(data);
    if (message != null) received.add(message);
  }

  @override
  void admit() {
    admitted = true;
  }

  @override
  Future<void> close() async {
    closed = true;
    await _incoming.close();
  }

  void say(Map<String, Object?> json) => _incoming.add(jsonEncode(json));

  T? last<T extends SignalingMessage>() => received.whereType<T>().lastOrNull;
}

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 20));

Map<String, Object?> _join(
  String name, {
  String code = '7788',
  String? client,
}) => {
  'type': 'join',
  'displayName': name,
  'accessCode': code,
  'protocolVersion': signalingProtocolVersion,
  'client': ?client,
};

void main() {
  late SignalingServerDataSource server;
  late _FakeConnection host;

  setUp(() async {
    server = SignalingServerDataSource();
    server.succession.configure(
      reach: RoomReach.internet,
      hostOwnsNetwork: false,
      internetId: '0123456789abcdef0123456789abcdef',
      hostSecret: 'secret',
    );
    await server.start(
      accessCode: '7788',
      roomName: 'Ruta',
      host: '127.0.0.1',
      port: 0,
    );
    host = _FakeConnection(remote: false, remoteKey: '127.0.0.1');
    server.accept(host);
    host.say(_join('Andrés'));
    await _settle();
  });

  tearDown(() async => server.stop());

  Future<_FakeConnection> enter(String name, {String? client}) async {
    final guest = _FakeConnection(remote: true, remoteKey: 'k-$name');
    server.accept(guest);
    guest.say(_join(name, client: client));
    await _settle();
    return guest;
  }

  test('AC1: a web join is marked web in welcome, peer_joined and the '
      'participant list', () async {
    final sofi = await enter('Sofi', client: 'web');

    final welcome = sofi.last<SignalingWelcomeMessage>()!;
    final me = welcome.participants.firstWhere((p) => p.id == welcome.peerId);
    expect(me.web, isTrue);
    expect(me.remote, isTrue);
    final joined = host.last<SignalingPeerJoinedMessage>()!;
    expect(joined.participant.displayName, 'Sofi');
    expect(joined.participant.web, isTrue);
    final listed = server.participants.firstWhere(
      (p) => p.displayName == 'Sofi',
    );
    expect(listed.web, isTrue);
  });

  test('AC1: a join without client enters as today, not web', () async {
    final leo = await enter('Leo');

    final welcome = leo.last<SignalingWelcomeMessage>()!;
    final me = welcome.participants.firstWhere((p) => p.id == welcome.peerId);
    expect(me.web, isFalse);
    expect(me.remote, isTrue);
    expect(host.last<SignalingPeerJoinedMessage>()!.participant.web, isFalse);
  });

  test('AC1: a web join follows the same rules: wrong code and full room are '
      'rejected', () async {
    final wrong = _FakeConnection(remote: true, remoteKey: 'k-wrong');
    server.accept(wrong);
    wrong.say(_join('Sofi', code: '0000', client: 'web'));
    await _settle();
    expect(
      wrong.last<SignalingRejectedMessage>()?.reason,
      RejectReason.invalidAccessCode,
    );

    for (final name in ['Ana', 'Leo', 'Bea', 'Teo', 'Ivo']) {
      await enter(name);
    }
    final seventh = await enter('Sofi', client: 'web');
    expect(
      seventh.last<SignalingRejectedMessage>()?.reason,
      RejectReason.roomFull,
    );
  });

  test(
    'AC2: a web participant is never in the succession nor in room_state',
    () async {
      await enter('Leo');
      final sofi = await enter('Sofi', client: 'web');
      final sofiId = sofi.last<SignalingWelcomeMessage>()!.peerId;

      final members = server.succession
          .snapshot(name: 'Ruta', accessCode: '7788')
          .members
          .map((m) => m.displayName)
          .toList();
      expect(members, ['Andrés', 'Leo']);
      final state = host.last<SignalingRoomStateMessage>()!.state;
      expect(state.members.map((m) => m.id), isNot(contains(sofiId)));
      expect(server.participants.map((p) => p.id), contains(sofiId));
    },
  );

  test(
    'AC2: the host cannot hand the room over to a web participant',
    () async {
      final sofi = await enter('Sofi', client: 'web');
      final sofiId = sofi.last<SignalingWelcomeMessage>()!.peerId;

      expect(await server.handOver(sofiId), isFalse);
      expect(server.isRunning, isTrue);
      expect(host.received.whereType<SignalingHostHandoverMessage>(), isEmpty);
    },
  );

  test(
    'AC2: a web participant that leaves does not touch the succession',
    () async {
      await enter('Leo');
      final sofi = await enter('Sofi', client: 'web');

      await sofi.close();
      await _settle();

      expect(
        server.participants.map((p) => p.displayName),
        isNot(contains('Sofi')),
      );
      expect(
        server.succession
            .snapshot(name: 'Ruta', accessCode: '7788')
            .members
            .map((m) => m.displayName),
        ['Andrés', 'Leo'],
      );
      expect(server.participants, hasLength(2));
    },
  );

  test('AC2 y AC3: room_state da el secreto maestro solo al anfitrión, un '
      'secreto individual a cada heredero no web y null a invitados web',
      () async {
    final publishedHashes = <List<String>>[];
    ({int nextTerm, String nextHash})? authorized;
    server
      ..onSuccessorHashesChanged = publishedHashes.add
      ..onAuthorizeHandover = ({required nextTerm, required nextHash}) {
        authorized = (nextTerm: nextTerm, nextHash: nextHash);
      };

    final leo = await enter('Leo');
    final bea = await enter('Bea');
    final sofi = await enter('Sofi', client: 'web');

    final webState = sofi.last<SignalingRoomStateMessage>()!.state;
    final leoState = leo.last<SignalingRoomStateMessage>()!.state;
    final beaState = bea.last<SignalingRoomStateMessage>()!.state;
    final hostState = host.last<SignalingRoomStateMessage>()!.state;

    expect(webState.hostSecret, isNull);
    expect(hostState.hostSecret, 'secret');
    expect(leoState.hostSecret, matches(RegExp(r'^[0-9a-f]{32}$')));
    expect(beaState.hostSecret, matches(RegExp(r'^[0-9a-f]{32}$')));
    expect(leoState.hostSecret, isNot('secret'));
    expect(beaState.hostSecret, isNot('secret'));
    expect(leoState.hostSecret, isNot(beaState.hostSecret));
    expect(webState, leoState.copyWith(hostSecret: null));
    expect(publishedHashes.last, [
      SuccessionLedger.sha256Hex(leoState.hostSecret!),
      SuccessionLedger.sha256Hex(beaState.hostSecret!),
    ]);

    final webRawState =
        sofi.rawReceived.lastWhere((m) => m['type'] == 'room_state')['state']
            as Map<String, dynamic>;
    expect(webRawState.containsKey('hostSecret'), isFalse);

    // Al salir Bea, se revoca su hash y se mantiene el de Leo.
    await bea.close();
    await _settle();
    expect(publishedHashes.last, [
      SuccessionLedger.sha256Hex(leoState.hostSecret!),
    ]);

    // handOver autoriza el turno siguiente con el hash de Leo.
    final leoId = leo.last<SignalingWelcomeMessage>()!.peerId;
    expect(await server.handOver(leoId), isTrue);
    expect(authorized, (
      nextTerm: 2,
      nextHash: SuccessionLedger.sha256Hex(leoState.hostSecret!),
    ));
  });

  test('AC1: si channel.web es true (open.w), aunque omita client:"web" queda '
      'marcado web sin hostSecret; solo los admitidos llaman admit()',
      () async {
    final spoofed = _FakeConnection(
      remote: true,
      remoteKey: 'k-spoof',
      web: true,
    );
    server.accept(spoofed);
    spoofed.say(_join('Mallory'));
    await _settle();

    final welcome = spoofed.last<SignalingWelcomeMessage>()!;
    final me = welcome.participants.firstWhere((p) => p.id == welcome.peerId);
    expect(me.web, isTrue);
    expect(spoofed.admitted, isTrue);
    expect(spoofed.last<SignalingRoomStateMessage>()!.state.hostSecret, isNull);
    expect(
      host.last<SignalingRoomStateMessage>()!.state.members.map((m) => m.id),
      isNot(contains(welcome.peerId)),
    );

    final rejected = _FakeConnection(remote: true, remoteKey: 'k-bad');
    server.accept(rejected);
    rejected.say(_join('Bad', code: '0000'));
    await _settle();
    expect(rejected.admitted, isFalse);
  });
}
