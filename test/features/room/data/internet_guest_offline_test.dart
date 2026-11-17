// AC1: CUANDO un invitado de una frecu por internet con traspaso pierde el socket y no alcanza el Worker ENTONCES no abre su relé de anfitrión ni la frecu pasa a `closed`: sigue en `reconnecting` aunque se agote el plan de caída, y CUANDO vuelve la red con el anfitrión vivo ENTONCES vuelve a la misma frecu como invitado.
// AC2: CUANDO la toma por internet falla por un error de red al abrir el relé ENTONCES cierra el relé y el servidor que abrió, deja de ser anfitrión y vuelve a reconectar con el plan de caída (sin `closed`); si después alcanza la nube y el anfitrión sigue caído, toma la frecu.
// AC3: CUANDO hay red y el anfitrión de verdad se cae ENTONCES el traspaso por internet funciona como hoy.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/core/constants/cloud_config.dart';
import 'package:frecu/core/network/network_return.dart';
import 'package:frecu/features/room/data/datasources/cloud_relay_datasource.dart';
import 'package:frecu/features/room/data/datasources/signaling_client_datasource.dart';
import 'package:frecu/features/room/data/datasources/signaling_server_datasource.dart';
import 'package:frecu/features/room/data/repositories/room_repository_impl.dart';
import 'package:frecu/features/room/domain/entities/participant.dart';
import 'package:frecu/features/room/domain/entities/room_reach.dart';
import 'package:frecu/features/room/domain/entities/room_status.dart';
import 'package:frecu/features/room/domain/entities/room_succession.dart';
import 'package:frecu/features/room/domain/repositories/room_handover.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_web_socket/shelf_web_socket.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Punto de encuentro falso con el contrato del Durable Object: turno
/// vigente, gracia con `host_lost` y 409 a un turno menor. Con
/// [guestsOffline], los invitados no llegan (503).
class _FakeCloud {
  HttpServer? _server;
  WebSocketChannel? host;
  final Map<String, WebSocketChannel> guests = {};
  int _next = 0;

  /// Turno vigente de la sala.
  int term = 0;

  /// Turno con que se conectó cada anfitrión, en orden.
  final List<int> hostTerms = [];

  /// Los invitados no llegan a la nube.
  bool guestsOffline = false;

  CloudConfig get config => CloudConfig('http://127.0.0.1:${_server!.port}');

  Future<void> start() async {
    _server = await shelf_io.serve(_handle, '127.0.0.1', 0);
  }

  FutureOr<Response> _handle(Request request) {
    final path = request.url.path;
    if (path.endsWith('/host')) {
      final asked =
          int.tryParse(request.url.queryParameters['term'] ?? '') ?? 0;
      if (asked < term) return Response(409);
      term = asked;
      hostTerms.add(asked);
      return webSocketHandler(
        (WebSocketChannel channel, String? _) => _acceptHost(channel),
      )(request);
    }
    if (guestsOffline) return Response(503);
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
      unawaited(guest.sink.close(3012));
    }
    channel.stream.listen(
      (data) {
        final envelope = jsonDecode(data as String) as Map<String, dynamic>;
        final guest = guests[envelope['c']];
        if (guest == null) return;
        if (envelope['t'] == 'msg') guest.sink.add(envelope['d']);
        if (envelope['t'] == 'close') unawaited(guest.sink.close());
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

  /// La nube corta solo el socket del invitado [id].
  Future<void> dropGuest(String id) async => guests[id]?.sink.close();

  /// El anfitrión se cae: la nube corta su socket.
  Future<void> dropHost() async => host?.sink.close();

  Future<void> stop() async => _server?.close(force: true);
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

/// Red de un teléfono de la prueba: si alcanza la nube y si su relé llega.
class _Network {
  bool cloudReachable = true;
  bool relayDown = false;
  int relayFailures = 0;
}

Future<T> _first<T>(Stream<T> stream, bool Function(T) test) =>
    stream.firstWhere(test).timeout(const Duration(seconds: 10));

bool _isClosed(RoomStatus status) =>
    status.maybeWhen(closed: (_) => true, orElse: () => false);

bool _isReconnecting(RoomStatus status) =>
    status.maybeWhen(reconnecting: (_, _) => true, orElse: () => false);

void main() {
  late _FakeCloud cloud;
  late int deadPort;

  setUp(() async {
    cloud = _FakeCloud();
    await cloud.start();
    // Un puerto sin nadie escuchando: conectar ahí falla por la red.
    final socket = await ServerSocket.bind('127.0.0.1', 0);
    deadPort = socket.port;
    await socket.close();
  });

  tearDown(() async => cloud.stop());

  /// Un teléfono con datos móviles (Android conserva la IP aunque no tenga
  /// salida) y su [network].
  RoomRepositoryImpl phone([_Network? network]) {
    final net = network ?? _Network();
    Future<List<NetworkInterface>> interfaces() async => [
      _Interface('rmnet_data9', ['10.20.30.40']),
    ];
    final repository = RoomRepositoryImpl(
      serverDataSource: SignalingServerDataSource(),
      clientDataSource: SignalingClientDataSource(),
      cloudRelayDataSource: CloudRelayDataSource(
        reconnectBaseDelay: const Duration(seconds: 30),
        maxReconnectDelay: const Duration(seconds: 30),
        networkWatcher: NetworkReturnWatcher(interfaces: () async => []),
        channelFactory: (uri) {
          if (!net.relayDown) return IOWebSocketChannel.connect(uri);
          net.relayFailures++;
          return IOWebSocketChannel.connect(
            Uri.parse('ws://127.0.0.1:$deadPort'),
          );
        },
      ),
      cloudConfig: cloud.config,
      cloudReachable: () async => net.cloudReachable,
      networkInterfacesProvider: interfaces,
      signalingPort: 0,
      reconnectBaseDelay: const Duration(milliseconds: 100),
    );
    addTearDown(repository.dispose);
    return repository;
  }

  /// Ana abre la frecu por internet y se une Beto con su [network].
  Future<(RoomRepositoryImpl, RoomRepositoryImpl)> openRoom(
    _Network network,
  ) async {
    final ana = phone();
    final created = await ana.createRoom(
      name: 'Ruta',
      accessCode: '1234',
      displayName: 'Ana',
      reach: RoomReach.internet,
    );
    final beto = phone(network);
    final joined = await beto.joinInternetRoom(
      internetId: created.dataOrNull!.internetId!,
      accessCode: '1234',
      displayName: 'Beto',
    );
    expect(joined.isSuccess, isTrue);
    await _first<RoomSuccession?>(
      beto.watchSuccession(),
      (s) => s?.members.length == 2 && s?.hostSecret != null,
    );
    return (ana, beto);
  }

  bool betoIsGuest(List<Participant> list) =>
      list.any((p) => p.isHost && p.displayName == 'Ana') &&
      list.any((p) => !p.isHost && p.displayName == 'Beto');

  test('AC1: a guest without network does not take the room nor leave it, '
      'and comes back to the same room when the network returns', () async {
    final network = _Network();
    final (ana, beto) = await openRoom(network);
    final statuses = <RoomStatus>[];
    final sub = beto.watchStatus().listen(statuses.add);
    addTearDown(sub.cancel);

    // Beto pierde Wi-Fi y datos: no llega a la nube; Ana sigue bien.
    network.cloudReachable = false;
    cloud.guestsOffline = true;
    await cloud.dropGuest('g1');

    // El plan de caída (≈0,6 s) se agota varias veces sin red.
    await Future<void>.delayed(const Duration(seconds: 3));
    expect(statuses.any(_isClosed), isFalse);
    expect(_isReconnecting(statuses.last), isTrue);
    expect(cloud.hostTerms, [1]);

    // Vuelve la red: Beto vuelve a la frecu de Ana como invitado.
    network.cloudReachable = true;
    cloud.guestsOffline = false;
    await _first(beto.watchStatus(), (s) => s == const RoomStatus.connected());
    await _first(beto.watchParticipants(), betoIsGuest);
    await _first(ana.watchParticipants(), betoIsGuest);
    expect(statuses.any(_isClosed), isFalse);
    expect(cloud.hostTerms, [1]);
  });

  test('AC2: a takeover whose relay fails for the network closes what it '
      'opened and keeps reconnecting, then takes the room', () async {
    final network = _Network()..relayDown = true;
    final (_, beto) = await openRoom(network);
    final statuses = <RoomStatus>[];
    final sub = beto.watchStatus().listen(statuses.add);
    addTearDown(sub.cancel);

    // Ana se cae; el relé de Beto no llega por la red.
    await cloud.dropHost();
    await Future<void>.delayed(const Duration(seconds: 2));
    expect(network.relayFailures, greaterThan(0));
    expect(statuses.any(_isClosed), isFalse);
    expect(cloud.hostTerms, [1]);

    // Vuelve la red: Beto toma la frecu.
    final change = _first(beto.watchHostChanges(), (c) => c.you);
    network.relayDown = false;
    final seen = await change;
    expect(seen.reason, HostChangeReason.lost);
    expect(cloud.hostTerms, [1, 2]);
    await _first(beto.watchStatus(), (s) => s == const RoomStatus.connected());
    expect(statuses.any(_isClosed), isFalse);
  });

  test('AC3: with network, a guest takes the room when the host is really '
      'lost', () async {
    final (_, beto) = await openRoom(_Network());
    final change = _first(beto.watchHostChanges(), (c) => c.you);
    await cloud.dropHost();

    final seen = await change;
    expect(seen.reason, HostChangeReason.lost);
    expect(cloud.hostTerms, [1, 2]);
  });
}
