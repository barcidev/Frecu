// AC5: CUANDO un teléfono toma la frecu (traspaso o caída) y había invitados web ENTONCES les guarda su lugar con su mismo id, fuera de la sucesión (no están en los `members` de `room_state`): su `join` con ese `peerId` recibe el `welcome` con su mismo id y `web: true`, y quien llega después recibe un id mayor que todos los heredados, también los de los invitados web.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/core/constants/cloud_config.dart';
import 'package:frecu/features/room/data/datasources/cloud_relay_datasource.dart';
import 'package:frecu/features/room/data/datasources/room_succession.dart';
import 'package:frecu/features/room/data/datasources/signaling_client_datasource.dart';
import 'package:frecu/features/room/data/datasources/signaling_server_datasource.dart';
import 'package:frecu/features/room/data/models/signaling_message.dart';
import 'package:frecu/features/room/data/repositories/room_repository_impl.dart';
import 'package:frecu/features/room/domain/entities/room_reach.dart';
import 'package:frecu/features/room/domain/entities/room_succession.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_web_socket/shelf_web_socket.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Punto de encuentro falso con el contrato del Durable Object: turno
/// vigente, gracia con `host_lost`, 404 sin anfitrión y, al llegar uno de
/// turno mayor, cierre de los invitados del anterior.
class _FakeCloud {
  HttpServer? _server;
  WebSocketChannel? host;
  final Map<String, WebSocketChannel> guests = {};
  int _next = 0;
  int term = 0;
  String? secretHash;
  final Set<String> successorHashes = {};
  ({int nextTerm, String nextHash})? handover;

  CloudConfig get config => CloudConfig('http://127.0.0.1:${_server!.port}');

  Future<void> start() async {
    _server = await shelf_io.serve(_handle, '127.0.0.1', 0);
  }

  static String? _bearerOf(Request request) {
    final raw = request.headers['authorization'];
    if (raw == null || !raw.startsWith('Bearer ')) return null;
    final token = raw.substring('Bearer '.length);
    return token.isEmpty ? null : token;
  }

  FutureOr<Response> _handle(Request request) {
    final path = request.url.path;
    if (path.endsWith('/host')) {
      final query = request.url.queryParameters;
      if (query.containsKey('secret')) return Response(401);
      final bearer = _bearerOf(request);
      if (bearer == null) return Response(401);
      final hash = SuccessionLedger.sha256Hex(bearer);
      final asked = int.tryParse(query['term'] ?? '') ?? 0;
      if (asked < term) return Response(409);
      if (secretHash != null && hash != secretHash) {
        final byHandover =
            handover != null &&
            handover!.nextTerm == asked &&
            handover!.nextHash == hash;
        final bySuccessor = successorHashes.contains(hash);
        if (!byHandover && !bySuccessor) return Response.forbidden('');
      }
      secretHash = hash;
      handover = null;
      successorHashes.clear();
      term = asked;
      return webSocketHandler(
        (WebSocketChannel channel, String? _) => _acceptHost(channel),
      )(request);
    }
    if (host == null) return Response.notFound('');
    return webSocketHandler(
      (WebSocketChannel channel, String? _) => _acceptGuest(channel),
    )(request);
  }

  void _acceptHost(WebSocketChannel channel) {
    final old = host;
    host = channel;
    if (old != null) unawaited(old.sink.close(4000));
    final waiting = List.of(guests.values);
    guests.clear();
    for (final guest in waiting) {
      unawaited(guest.sink.close());
    }
    channel.stream.listen(
      (data) {
        final envelope = jsonDecode(data as String) as Map<String, dynamic>;
        final type = envelope['t'];
        if (type == 'successors') {
          successorHashes
            ..clear()
            ..addAll((envelope['hashes'] as List<dynamic>).cast<String>());
          return;
        }
        if (type == 'handover') {
          handover = (
            nextTerm: envelope['nextTerm'] as int,
            nextHash: envelope['nextHash'] as String,
          );
          return;
        }
        final guest = guests[envelope['c']];
        if (guest == null) return;
        if (type == 'msg') guest.sink.add(envelope['d']);
        if (type == 'close') unawaited(guest.sink.close());
      },
      onDone: () {
        if (!identical(host, channel)) return;
        host = null;
        for (final guest in guests.values) {
          guest.sink.add(jsonEncode({'t': 'host_lost'}));
        }
      },
    );
  }

  void _acceptGuest(WebSocketChannel channel) {
    final id = 'g${++_next}';
    guests[id] = channel;
    host?.sink.add(jsonEncode({'t': 'open', 'c': id, 'k': 'k$id'}));
    channel.stream.listen(
      (data) => host?.sink.add(jsonEncode({'t': 'msg', 'c': id, 'd': data})),
      onDone: () {
        if (guests.remove(id) == null) return;
        host?.sink.add(jsonEncode({'t': 'close', 'c': id}));
      },
    );
  }

  /// El anfitrión se cae: la nube corta su socket.
  Future<void> dropHost() async => host?.sink.close();

  Future<void> stop() async => _server?.close(force: true);
}

/// Invitado desde el navegador: un socket de invitado crudo que habla el
/// protocolo como `cloud/guest/session.ts`.
class _WebGuest {
  _WebGuest(Uri uri) : _channel = WebSocketChannel.connect(uri) {
    _channel.stream.listen((data) {
      final message = SignalingMessage.tryDecode(data as String);
      if (message != null) _messages.add(message);
    }, onDone: () => unawaited(_messages.close()));
  }

  final WebSocketChannel _channel;
  final StreamController<SignalingMessage> _messages =
      StreamController<SignalingMessage>.broadcast();

  /// Envía su `join` web (con [peerId] y [term] al volver) y espera el
  /// `welcome`.
  Future<SignalingWelcomeMessage> join({
    String name = 'Sofi',
    String? peerId,
    int? term,
  }) {
    final welcome = _messages.stream
        .where((m) => m is SignalingWelcomeMessage)
        .cast<SignalingWelcomeMessage>()
        .first
        .timeout(const Duration(seconds: 10));
    _channel.sink.add(
      jsonEncode({
        'type': 'join',
        'displayName': name,
        'accessCode': '1234',
        'protocolVersion': signalingProtocolVersion,
        'client': 'web',
        'peerId': ?peerId,
        'term': ?term,
      }),
    );
    return welcome;
  }

  /// Sale a propósito: el anfitrión lo saca al instante.
  Future<void> leave() async {
    _channel.sink.add(jsonEncode({'type': 'leave'}));
    await _channel.sink.close();
  }

  Future<void> close() async => _channel.sink.close();
}

/// Interfaz de red de mentira con sus direcciones.
class _Interface implements NetworkInterface {
  _Interface(this.name, List<String> addresses)
    : addresses = [for (final a in addresses) _Address(a)];

  @override
  final String name;

  @override
  int get index => 0;

  @override
  final List<InterfaceAddress> addresses;
}

class _Address implements InterfaceAddress {
  _Address(String text) : _ip = InternetAddress(text);

  final InternetAddress _ip;

  @override
  String get address => _ip.address;

  @override
  bool get isLoopback => _ip.isLoopback;

  @override
  InternetAddressType get type => _ip.type;

  @override
  int get prefixLength => 24;

  @override
  InternetAddress? get broadcast => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<T> _first<T>(Stream<T> stream, bool Function(T) test) =>
    stream.firstWhere(test).timeout(const Duration(seconds: 10));

int _number(String peerId) => int.parse(peerId.replaceFirst('peer_', ''));

void main() {
  late _FakeCloud cloud;

  setUp(() async {
    cloud = _FakeCloud();
    await cloud.start();
  });

  tearDown(() async => cloud.stop());

  RoomRepositoryImpl phone() {
    final repository = RoomRepositoryImpl(
      serverDataSource: SignalingServerDataSource(),
      clientDataSource: SignalingClientDataSource(),
      cloudRelayDataSource: CloudRelayDataSource(
        reconnectBaseDelay: const Duration(seconds: 30),
      ),
      cloudConfig: cloud.config,
      networkInterfacesProvider: () async => [
        _Interface('pdp_ip0', ['10.20.30.40']),
      ],
      signalingPort: 0,
      reconnectBaseDelay: const Duration(milliseconds: 200),
    );
    addTearDown(repository.dispose);
    return repository;
  }

  /// Ana abre la frecu por internet, Beto se une con la app y Sofi desde
  /// el navegador, en ese orden. Antes de Sofi entra y sale otro invitado
  /// web, para que su id no sea el siguiente a los de la sucesión. Devuelve
  /// también el id de Sofi.
  Future<(RoomRepositoryImpl, RoomRepositoryImpl, String, String)>
  room() async {
    final ana = phone();
    final beto = phone();
    final created = await ana.createRoom(
      name: 'Ruta',
      accessCode: '1234',
      displayName: 'Ana',
      reach: RoomReach.internet,
    );
    final internetId = created.dataOrNull!.internetId!;
    final joined = await beto.joinInternetRoom(
      internetId: internetId,
      accessCode: '1234',
      displayName: 'Beto',
    );
    expect(joined.isSuccess, isTrue);
    final uno = _WebGuest(cloud.config.guestSocket(internetId));
    final first = await uno.join(name: 'Uno');
    await uno.leave();
    await _first(
      beto.watchParticipants(),
      (list) => list.isNotEmpty && list.every((p) => p.id != first.peerId),
    );
    final sofi = _WebGuest(cloud.config.guestSocket(internetId));
    addTearDown(sofi.close);
    final welcome = await sofi.join();
    expect(_number(welcome.peerId), greaterThan(_number(first.peerId)));
    await _first(
      beto.watchParticipants(),
      (list) => list.any((p) => p.id == welcome.peerId && p.web),
    );
    await _first<RoomSuccession?>(
      beto.watchSuccession(),
      (s) => s?.members.length == 2 && s?.hostSecret != null,
    );
    return (ana, beto, internetId, welcome.peerId);
  }

  /// Sofi vuelve al mismo socket de invitado con su id y el turno que
  /// conocía: [heir] la recibe en su mismo lugar, y quien llega después
  /// recibe un id mayor.
  Future<void> comesBack(
    RoomRepositoryImpl heir,
    String internetId,
    String sofiId,
  ) async {
    final sofi = _WebGuest(cloud.config.guestSocket(internetId));
    addTearDown(sofi.close);
    final welcome = await sofi.join(peerId: sofiId, term: 1);

    expect(welcome.peerId, sofiId);
    final me = welcome.participants.firstWhere((p) => p.id == sofiId);
    expect(me.web, isTrue);
    expect(me.remote, isTrue);
    expect(
      welcome.participants.where((p) => p.isHost).single.displayName,
      'Beto',
    );
    expect(heir.succession!.order, isNot(contains(sofiId)));

    final leo = phone();
    final joined = await leo.joinInternetRoom(
      internetId: internetId,
      accessCode: '1234',
      displayName: 'Leo',
    );
    expect(joined.isSuccess, isTrue);
    expect(_number(leo.localParticipantId!), greaterThan(_number(sofiId)));
  }

  test('AC5: after a handover the new host keeps the web guest seat with '
      'the same id, outside the succession', () async {
    final (ana, beto, internetId, sofiId) = await room();
    final heirChange = _first(beto.watchHostChanges(), (c) => c.you);

    expect((await ana.handOver(beto.localParticipantId!)).isSuccess, isTrue);
    await heirChange;

    await comesBack(beto, internetId, sofiId);
  });

  test('AC5: after the host drops the successor keeps the web guest seat '
      'with the same id', () async {
    final (_, beto, internetId, sofiId) = await room();
    final heirChange = _first(beto.watchHostChanges(), (c) => c.you);

    await cloud.dropHost();
    await heirChange;

    await comesBack(beto, internetId, sofiId);
  });
}
