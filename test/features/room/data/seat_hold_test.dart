// AC1: CUANDO se cae el socket de un invitado ENTONCES el anfitrión no envía `peer_left` ni un `room_state` sin él durante 30 s (`seatHold`), y la persona sigue en la lista y en su puesto de la sucesión.
// AC2: CUANDO el invitado vuelve dentro de la espera con un `join` con su `peerId`, el código correcto y el mismo nombre ENTONCES recibe un `welcome` con su mismo id, conserva su puesto y su hora de llegada en la sucesión, y los demás no reciben `peer_joined`. Esto también vale si el anfitrión aún no había notado la caída: su socket viejo se cierra.
// AC3: CUANDO pasa la espera sin que vuelva ENTONCES el anfitrión envía `peer_left` y la sucesión sin él. Si vuelve después, entra con un id nuevo, al final.
// AC4: CUANDO un `join` trae el `peerId` de un lugar guardado con otro nombre ENTONCES recibe un id nuevo y el lugar sigue guardado.
// AC5: CUANDO un invitado sale de la frecu ENTONCES envía `leave` antes de cerrar el socket, y el anfitrión envía `peer_left` y la sucesión sin él al instante.
// AC6: CUANDO un invitado se reconecta de forma normal ENTONCES su `join` lleva su id en `peerId`, y al recibir el `welcome` con su mismo id el repositorio lo sigue reconociendo con ese id.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/core/constants/network_constants.dart';
import 'package:frecu/features/room/data/datasources/signaling_client_datasource.dart';
import 'package:frecu/features/room/data/datasources/signaling_server_datasource.dart';
import 'package:frecu/features/room/data/models/signaling_message.dart';
import 'package:frecu/features/room/data/repositories/room_repository_impl.dart';
import 'package:frecu/features/room/domain/entities/participant.dart';
import 'package:frecu/features/room/domain/entities/room_reach.dart';
import 'package:frecu/features/room/domain/entities/room_status.dart';
import 'package:frecu/features/room/domain/entities/room_succession.dart';

/// Un participante de mentira conectado al servidor, con lo que recibe.
class _Peer {
  final SignalingClientDataSource client = SignalingClientDataSource();
  final List<SignalingMessage> received = [];
  StreamSubscription<SignalingMessage>? _sub;
  bool _closed = false;
  String? id;
  String? sessionToken;

  Future<void> join(
    SignalingServerDataSource server,
    String name, {
    String? peerId,
    String? sessionToken,
  }) async {
    await client.connect(Uri.parse('ws://127.0.0.1:${server.port}'));
    _sub = client.messages.listen(received.add);
    client.send(
      SignalingMessage.join(
        displayName: name,
        accessCode: '4821',
        peerId: peerId,
        sessionToken: sessionToken,
      ),
    );
    await _until(() => received.any((m) => m is SignalingWelcomeMessage));
    final welcome = received.whereType<SignalingWelcomeMessage>().first;
    id = welcome.peerId;
    this.sessionToken = welcome.sessionToken;
  }

  /// El último `room_state` que recibió.
  RoomSuccession? get state =>
      received.whereType<SignalingRoomStateMessage>().lastOrNull?.state;

  List<String> get left => [
    for (final m in received.whereType<SignalingPeerLeftMessage>()) m.peerId,
  ];

  List<String> get joined => [
    for (final m in received.whereType<SignalingPeerJoinedMessage>())
      m.participant.id,
  ];

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _sub?.cancel();
    await client.dispose();
  }
}

Future<void> _until(bool Function() done) async {
  final deadline = DateTime.now().add(const Duration(seconds: 3));
  while (!done()) {
    if (DateTime.now().isAfter(deadline)) fail('Timed out waiting');
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

Future<void> _wait(Duration duration) => Future<void>.delayed(duration);

void main() {
  SignalingServerDataSource? opened;
  SignalingServerDataSource server() => opened!;
  late _Peer andres;
  late _Peer ana;
  late _Peer leo;
  final extra = <_Peer>[];

  Future<void> open(Duration seatHold) async {
    final server = opened = SignalingServerDataSource(seatHold: seatHold);
    server.succession.configure(
      reach: RoomReach.local,
      hostOwnsNetwork: false,
      hostAddress: '192.168.1.20',
    );
    await server.start(
      accessCode: '4821',
      roomName: 'Ruta 40',
      host: '127.0.0.1',
      port: 0,
    );
    await andres.join(server, 'Andrés');
    await ana.join(server, 'Ana');
    await leo.join(server, 'Leo');
    await _until(() => andres.state?.members.length == 3);
  }

  _Peer another() {
    final peer = _Peer();
    extra.add(peer);
    return peer;
  }

  setUp(() {
    andres = _Peer();
    ana = _Peer();
    leo = _Peer();
    extra.clear();
  });

  tearDown(() async {
    for (final peer in [andres, ana, leo, ...extra]) {
      await peer.close();
    }
    await opened?.dispose();
    opened = null;
  });

  test('AC1: el lugar se guarda 30 s por defecto fuera de las pruebas', () {
    expect(NetworkConstants.seatHold, const Duration(seconds: 30));
  });

  test('AC1: si se cae el socket de un invitado, sigue en la lista y en su '
      'puesto, sin peer_left', () async {
    await open(const Duration(seconds: 30));
    final order = andres.state!.order;

    await ana.close();
    await _wait(const Duration(milliseconds: 300));

    expect(andres.left, isEmpty);
    expect(leo.left, isEmpty);
    expect(andres.state!.order, order);
    expect(server().participants.map((p) => p.id), contains(ana.id));
  });

  test('AC3: vuelve con su id, su nombre y su sessionToken a su mismo puesto '
      'y hora de llegada, sin peer_joined', () async {
    await open(const Duration(seconds: 30));
    final before = andres.state!;
    final anaId = ana.id!;
    final anaToken = ana.sessionToken!;
    expect(anaToken, matches(RegExp(r'^[0-9a-f]{32}$')));
    expect(anaToken, isNot(andres.sessionToken));
    await ana.close();
    await _wait(const Duration(milliseconds: 100));
    final joinedBefore = [...leo.joined];

    final back = another();
    await back.join(server(), 'Ana', peerId: anaId, sessionToken: anaToken);

    expect(back.id, anaId);
    await _wait(const Duration(milliseconds: 100));
    expect(leo.joined, joinedBefore);
    expect(andres.left, isEmpty);
    final after = andres.state!;
    expect(after.order, before.order);
    expect(after.members[1].joinedAt, before.members[1].joinedAt);
  });

  test('AC2: un atacante sin sessionToken o con token equivocado no puede '
      'suplantar ni expulsar a un participante activo o en espera', () async {
    await open(const Duration(seconds: 30));
    final anaId = ana.id!;
    var anaClosed = false;
    ana.client.connectionState.listen((up) {
      if (!up) anaClosed = true;
    });

    final noToken = another();
    await noToken.join(server(), 'Ana', peerId: anaId);
    expect(noToken.id, isNot(anaId));

    final badToken = another();
    await badToken.join(
      server(),
      'Ana',
      peerId: anaId,
      sessionToken: '00000000000000000000000000000000',
    );
    expect(badToken.id, isNot(anaId));
    await _wait(const Duration(milliseconds: 100));
    expect(anaClosed, isFalse);

    // Con el asiento en espera (_held) tampoco puede robarlo sin el token.
    await ana.close();
    await _wait(const Duration(milliseconds: 100));
    final stealHeld = another();
    await stealHeld.join(
      server(),
      'Ana',
      peerId: anaId,
      sessionToken: 'ffffffffffffffffffffffffffffffff',
    );
    expect(stealHeld.id, isNot(anaId));
  });

  test('AC3: si el anfitrión aún no notó la caída, con su sessionToken toma '
      'su lugar y cierra el socket viejo', () async {
    await open(const Duration(seconds: 30));
    final order = andres.state!.order;
    final anaId = ana.id!;
    final anaToken = ana.sessionToken!;
    var oldClosed = false;
    ana.client.connectionState.listen((up) {
      if (!up) oldClosed = true;
    });

    final back = another();
    await back.join(server(), 'Ana', peerId: anaId, sessionToken: anaToken);

    expect(back.id, anaId);
    await _until(() => oldClosed);
    expect(andres.left, isEmpty);
    expect(andres.state!.order, order);
    expect(server().participants.where((p) => p.id == anaId), hasLength(1));
  });

  test('AC3: pasada la espera sale con peer_left y, si vuelve, entra al '
      'final con un id nuevo', () async {
    await open(const Duration(milliseconds: 200));
    final anaId = ana.id!;
    await ana.close();

    await _until(() => andres.left.contains(anaId));
    await _until(() => andres.state!.members.length == 2);
    expect(andres.state!.order, [andres.id, leo.id]);

    final back = another();
    await back.join(server(), 'Ana', peerId: anaId);

    expect(back.id, isNot(anaId));
    await _until(() => andres.state!.members.length == 3);
    expect(andres.state!.order, [andres.id, leo.id, back.id]);
  });

  test('AC4: con otro nombre recibe un id nuevo y el lugar sigue '
      'guardado', () async {
    await open(const Duration(seconds: 30));
    final anaId = ana.id!;
    final anaToken = ana.sessionToken!;
    await ana.close();
    await _wait(const Duration(milliseconds: 100));

    final other = another();
    await other.join(server(), 'Intrusa', peerId: anaId, sessionToken: anaToken);

    expect(other.id, isNot(anaId));
    final back = another();
    await back.join(server(), 'Ana', peerId: anaId, sessionToken: anaToken);
    expect(back.id, anaId);
    expect(andres.left, isEmpty);
  });

  test('AC5: con leave sale al instante aunque el lugar se guarde', () async {
    await open(const Duration(seconds: 30));
    final anaId = ana.id!;

    ana.client.send(const SignalingMessage.leave());

    await _until(() => andres.left.contains(anaId));
    await _until(() => leo.state!.members.length == 2);
    expect(leo.state!.order, [andres.id, leo.id]);
  });

  test('AC5: leave viaja como JSON con su tipo', () {
    final json = const SignalingMessage.leave().toJson();
    expect(json['type'], 'leave');
    expect(SignalingMessage.fromJson(json), isA<SignalingLeaveMessage>());
  });

  group('El invitado vuelve con su id y sale con leave', () {
    late RoomRepositoryImpl host;
    late SignalingClientDataSource guestClient;
    late RoomRepositoryImpl guest;
    var hostPeople = <Participant>[];
    final hostSeen = <int>[];
    StreamSubscription<List<Participant>>? hostSub;

    setUp(() async {
      host = RoomRepositoryImpl(
        serverDataSource: SignalingServerDataSource(
          seatHold: const Duration(seconds: 30),
        ),
        clientDataSource: SignalingClientDataSource(),
        networkInterfacesProvider: () async => [],
        signalingPort: 0,
      );
      guestClient = SignalingClientDataSource();
      guest = RoomRepositoryImpl(
        serverDataSource: SignalingServerDataSource(),
        clientDataSource: guestClient,
        networkInterfacesProvider: () async => [],
        signalingPort: 0,
      );
      hostSeen.clear();
      hostSub = host.watchParticipants().listen((people) {
        hostPeople = people;
        hostSeen.add(people.length);
      });
      final room = (await host.createRoom(
        name: 'Ruta 40',
        accessCode: '4821',
        displayName: 'Andrés',
      )).dataOrNull!;
      final joined = await guest.joinRoom(
        hostAddress: '127.0.0.1',
        port: room.port,
        accessCode: '4821',
        displayName: 'Ana',
      );
      expect(joined.isSuccess, isTrue);
      await _until(() => hostPeople.length == 2);
      hostSeen.clear();
    });

    tearDown(() async {
      await hostSub?.cancel();
      await guest.dispose();
      await host.dispose();
    });

    test('AC6: al reconectar vuelve con su mismo id y su puesto', () async {
      final firstId = guest.localParticipantId;
      var reconnecting = false;
      var back = false;
      final statuses = guest.watchStatus().listen((status) {
        status.maybeWhen(
          reconnecting: (_, _) => reconnecting = true,
          connected: () => back = reconnecting,
          orElse: () => null,
        );
      });

      await guestClient.disconnect();
      await _until(() => back);

      expect(guest.localParticipantId, firstId);
      expect(hostSeen.where((n) => n < 2), isEmpty);
      expect(hostPeople.map((p) => p.id), [host.localParticipantId, firstId]);
      await statuses.cancel();
    });

    test('AC5: al salir, el anfitrión la saca al instante', () async {
      await guest.leaveRoom();

      await _until(() => hostPeople.length == 1);
    });
  });
}
