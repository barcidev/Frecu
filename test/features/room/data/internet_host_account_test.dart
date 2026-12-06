// Abrir una frecu por internet manda la sesión de la cuenta de Frecu en
// `X-Frecu-Session`, aparte del secreto de la sala en `Authorization`
// (docs/cuentas.md, «Abrir una frecu por internet»).
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/core/constants/cloud_config.dart';
import 'package:frecu/core/error/failure.dart';
import 'package:frecu/features/room/data/datasources/cloud_relay_datasource.dart';
import 'package:frecu/features/room/data/datasources/signaling_client_datasource.dart';
import 'package:frecu/features/room/data/datasources/signaling_server_datasource.dart';
import 'package:frecu/features/room/data/repositories/room_repository_impl.dart';
import 'package:frecu/features/room/domain/entities/room_reach.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_web_socket/shelf_web_socket.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Nube falsa que anota las cabeceras del anfitrión y lo acepta.
class _Cloud {
  HttpServer? _server;
  final hostHeaders = <Map<String, String>>[];
  final _sockets = <WebSocketChannel>[];

  /// Rechaza la sesión antes del upgrade, como el Worker con una sesión que
  /// ya no vale.
  bool rejectSession = false;

  CloudConfig get config => CloudConfig('http://127.0.0.1:${_server!.port}');

  Future<void> start() async {
    _server = await shelf_io.serve(_handle, '127.0.0.1', 0);
  }

  FutureOr<Response> _handle(Request request) {
    if (!request.url.path.endsWith('/host')) return Response.notFound('');
    hostHeaders.add(request.headers);
    if (rejectSession) {
      return Response.unauthorized('{"error":"no_session"}');
    }
    return webSocketHandler((WebSocketChannel channel, String? _) {
      _sockets.add(channel);
      channel.stream.listen((_) {});
    })(request);
  }

  Future<void> stop() async {
    for (final socket in _sockets) {
      await socket.sink.close();
    }
    await _server?.close(force: true);
  }
}

class _Interface implements NetworkInterface {
  _Interface(this.name, String address) : addresses = [_Address(address)];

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

void main() {
  late _Cloud cloud;

  setUp(() async {
    cloud = _Cloud();
    await cloud.start();
  });

  tearDown(() async => cloud.stop());

  RoomRepositoryImpl repository(Future<String?> Function()? session) {
    final repo = RoomRepositoryImpl(
      serverDataSource: SignalingServerDataSource(),
      clientDataSource: SignalingClientDataSource(),
      cloudRelayDataSource: CloudRelayDataSource(
        reconnectBaseDelay: const Duration(seconds: 30),
      ),
      cloudConfig: cloud.config,
      networkInterfacesProvider: () async => [
        _Interface('pdp_ip0', '10.20.30.40'),
      ],
      signalingPort: 0,
      accountSession: session,
    );
    addTearDown(repo.dispose);
    return repo;
  }

  test('con cuenta, el anfitrión manda su sesión al abrir', () async {
    final result = await repository(() async => 'session-1').createRoom(
      name: 'Ruta',
      accessCode: '1234',
      displayName: 'Ana',
      reach: RoomReach.internet,
    );
    expect(result.isSuccess, isTrue);
    final headers = cloud.hostHeaders.single;
    expect(headers[CloudConfig.sessionHeader.toLowerCase()], 'session-1');
    expect(headers['authorization'], startsWith('Bearer '));
  });

  test(
    'si la nube rechaza la sesión, falla por la cuenta y no por la red',
    () async {
      cloud.rejectSession = true;
      final result = await repository(() async => 'vencida').createRoom(
        name: 'Ruta',
        accessCode: '1234',
        displayName: 'Ana',
        reach: RoomReach.internet,
      );
      expect(
        result.failureOrNull,
        const Failure.account(AccountFailureReason.noSession),
      );
    },
  );

  test('sin cuenta no manda la cabecera de sesión', () async {
    await repository(() async => null).createRoom(
      name: 'Ruta',
      accessCode: '1234',
      displayName: 'Ana',
      reach: RoomReach.internet,
    );
    expect(
      cloud.hostHeaders.single.containsKey(
        CloudConfig.sessionHeader.toLowerCase(),
      ),
      isFalse,
    );
  });
}
