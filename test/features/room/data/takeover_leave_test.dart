// AC3: CUANDO alguien sale de la frecu mientras su teléfono está abriendo el servidor para tomarla (traspaso por internet) ENTONCES al terminar de abrirse el servidor se cierra y el relé no se abre: nada queda escuchando ni reintentando contra la nube.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/core/constants/cloud_config.dart';
import 'package:frecu/core/network/tls_identity.dart';
import 'package:frecu/features/room/data/datasources/cloud_relay_datasource.dart';
import 'package:frecu/features/room/data/datasources/signaling_client_datasource.dart';
import 'package:frecu/features/room/data/datasources/signaling_server_datasource.dart';
import 'package:frecu/features/room/data/repositories/room_repository_impl.dart';
import 'package:frecu/features/room/domain/entities/room_note.dart';
import 'package:frecu/features/room/domain/entities/room_reach.dart';
import 'package:frecu/features/room/domain/entities/room_succession.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_web_socket/shelf_web_socket.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Punto de encuentro falso: un anfitrión por turno y sus invitados.
class _FakeCloud {
  HttpServer? _server;
  WebSocketChannel? host;
  final Map<String, WebSocketChannel> guests = {};
  int _next = 0;

  /// Intentos de abrir un relé de anfitrión, con su turno, en orden.
  final List<int> hostTerms = [];

  CloudConfig get config => CloudConfig('http://127.0.0.1:${_server!.port}');

  Future<void> start() async {
    _server = await shelf_io.serve(_handle, '127.0.0.1', 0);
  }

  FutureOr<Response> _handle(Request request) {
    final path = request.url.path;
    if (path.endsWith('/host')) {
      final term = int.tryParse(request.url.queryParameters['term'] ?? '');
      hostTerms.add(term ?? 0);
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
    host = channel;
    channel.stream.listen(
      (data) {
        final envelope = jsonDecode(data as String) as Map<String, dynamic>;
        final guest = guests[envelope['c']];
        if (guest == null) return;
        if (envelope['t'] == 'msg') guest.sink.add(envelope['d']);
        if (envelope['t'] == 'close') unawaited(guest.sink.close());
      },
      onDone: () {
        if (identical(host, channel)) host = null;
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

  Future<void> stop() async => _server?.close(force: true);
}

/// Servidor de señalización que, con [gate], se queda abriendo hasta que
/// la compuerta se abre; [opening] avisa cuando empieza a abrir.
class _GatedServer extends SignalingServerDataSource {
  Completer<void>? gate;
  final Completer<void> opening = Completer<void>();

  @override
  Future<void> start({
    required String accessCode,
    String? roomName,
    String host = '0.0.0.0',
    int port = 0,
    RoomNote? note,
    TlsIdentity? tls,
  }) async {
    final waiting = gate;
    if (waiting != null) {
      if (!opening.isCompleted) opening.complete();
      await waiting.future;
    }
    return super.start(
      accessCode: accessCode,
      roomName: roomName,
      host: host,
      port: port,
      note: note,
      tls: tls,
    );
  }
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

void main() {
  late _FakeCloud cloud;

  setUp(() async {
    cloud = _FakeCloud();
    await cloud.start();
  });

  tearDown(() async => cloud.stop());

  /// Un teléfono con datos móviles, con su servidor y su relé.
  RoomRepositoryImpl phone(
    SignalingServerDataSource server,
    CloudRelayDataSource relay,
  ) {
    final repository = RoomRepositoryImpl(
      serverDataSource: server,
      clientDataSource: SignalingClientDataSource(),
      cloudRelayDataSource: relay,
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

  CloudRelayDataSource relay() => CloudRelayDataSource(
    reconnectBaseDelay: const Duration(milliseconds: 20),
    maxReconnectDelay: const Duration(milliseconds: 40),
  );

  test('AC3: leaving while the phone opens the server to take the room '
      'closes that server and never opens the relay', () async {
    final ana = phone(SignalingServerDataSource(), relay());
    final betoServer = _GatedServer();
    final betoRelay = relay();
    final beto = phone(betoServer, betoRelay);

    final created = await ana.createRoom(
      name: 'Ruta',
      accessCode: '1234',
      displayName: 'Ana',
      reach: RoomReach.internet,
    );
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
    expect(cloud.hostTerms, [1]);

    final gate = Completer<void>();
    betoServer.gate = gate;
    expect((await ana.handOver(beto.localParticipantId!)).isSuccess, isTrue);
    await betoServer.opening.future.timeout(const Duration(seconds: 10));

    expect((await beto.leaveRoom()).isSuccess, isTrue);
    gate.complete();
    await Future<void>.delayed(const Duration(milliseconds: 500));

    expect(betoServer.isRunning, isFalse);
    expect(betoRelay.isConnected, isFalse);
    expect(cloud.hostTerms, [1]);
  });
}
