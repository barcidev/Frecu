// AC1: CUANDO el anfitrión cierra una frecu por internet ENTONCES su servidor envía `room_closed` por el relé antes de cerrarlo, el invitado de la app pasa a «cerrada» con `host_closed` (no a reconectar ni a traspaso) y el relé se cierra con el código `4001`.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/core/constants/cloud_config.dart';
import 'package:frecu/features/room/data/datasources/cloud_relay_datasource.dart';
import 'package:frecu/features/room/data/datasources/signaling_client_datasource.dart';
import 'package:frecu/features/room/data/datasources/signaling_server_datasource.dart';
import 'package:frecu/features/room/data/repositories/room_repository_impl.dart';
import 'package:frecu/features/room/domain/entities/room_reach.dart';
import 'package:frecu/features/room/domain/entities/room_status.dart';
import 'package:frecu/features/room/domain/entities/room_succession.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_web_socket/shelf_web_socket.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Punto de encuentro falso: el contrato del Durable Object, que además
/// anota lo que el anfitrión le manda a cada invitado y su código de cierre.
class _FakeCloud {
  HttpServer? _server;
  WebSocketChannel? host;
  final Map<String, WebSocketChannel> guests = {};
  int _next = 0;

  /// Sobres del anfitrión, en el orden en que llegaron.
  final List<Map<String, dynamic>> envelopes = [];

  /// Códigos con que cada anfitrión cerró su relé, en orden.
  final List<int?> hostCloseCodes = [];

  /// Se completa cuando el primer anfitrión cierra su relé.
  final Completer<void> hostClosed = Completer<void>();

  CloudConfig get config => CloudConfig('http://127.0.0.1:${_server!.port}');

  Future<void> start() async {
    _server = await shelf_io.serve(
      (request) {
        final path = request.url.path;
        return webSocketHandler((WebSocketChannel channel, String? _) {
          if (path.endsWith('/host')) {
            host = channel;
            channel.stream.listen(
              (data) {
                final envelope =
                    jsonDecode(data as String) as Map<String, dynamic>;
                envelopes.add(envelope);
                final guest = guests[envelope['c']];
                if (guest == null) return;
                if (envelope['t'] == 'msg') guest.sink.add(envelope['d']);
                if (envelope['t'] == 'close') unawaited(guest.sink.close());
              },
              onDone: () {
                hostCloseCodes.add(channel.closeCode);
                if (!hostClosed.isCompleted) hostClosed.complete();
                if (!identical(host, channel)) return;
                host = null;
                final dropped = List.of(guests.values);
                guests.clear();
                for (final guest in dropped) {
                  unawaited(guest.sink.close());
                }
              },
            );
          } else {
            final id = 'g${++_next}';
            guests[id] = channel;
            host?.sink.add(jsonEncode({'t': 'open', 'c': id, 'k': 'k$id'}));
            channel.stream.listen(
              (data) =>
                  host?.sink.add(jsonEncode({'t': 'msg', 'c': id, 'd': data})),
              onDone: () {
                guests.remove(id);
                host?.sink.add(jsonEncode({'t': 'close', 'c': id}));
              },
            );
          }
        })(request);
      },
      '127.0.0.1',
      0,
    );
  }

  Future<void> stop() async => _server?.close(force: true);
}

/// Si [envelope] lleva a un invitado el `room_closed` del anfitrión.
bool _isRoomClosed(Map<String, dynamic> envelope) {
  if (envelope['t'] != 'msg') return false;
  final data = envelope['d'];
  if (data is! String) return false;
  final message = jsonDecode(data) as Map<String, dynamic>;
  return message['type'] == 'room_closed';
}

void main() {
  late _FakeCloud cloud;
  late RoomRepositoryImpl host;
  late RoomRepositoryImpl guest;

  setUp(() async {
    cloud = _FakeCloud();
    await cloud.start();
    host = RoomRepositoryImpl(
      serverDataSource: SignalingServerDataSource(),
      clientDataSource: SignalingClientDataSource(),
      cloudRelayDataSource: CloudRelayDataSource(
        reconnectBaseDelay: const Duration(seconds: 30),
      ),
      cloudConfig: cloud.config,
      networkInterfacesProvider: () async => [],
      signalingPort: 0,
    );
    guest = RoomRepositoryImpl(
      serverDataSource: SignalingServerDataSource(),
      clientDataSource: SignalingClientDataSource(),
      cloudConfig: cloud.config,
      cloudRelayDataSource: CloudRelayDataSource(
        reconnectBaseDelay: const Duration(seconds: 30),
      ),
      networkInterfacesProvider: () async => [_Interface('pdp_ip0')],
      signalingPort: 0,
      maxReconnectAttempts: 1,
    );
  });

  tearDown(() async {
    await guest.dispose();
    await host.dispose();
    await cloud.stop();
  });

  test('AC1: closing an internet room sends room_closed through the relay '
      'before closing it with 4001, and the guest sees it closed', () async {
    final room = (await host.createRoom(
      name: 'Ruta',
      accessCode: '1234',
      displayName: 'Ana',
      reach: RoomReach.internet,
    )).dataOrNull!;
    final joined = await guest.joinInternetRoom(
      internetId: room.internetId!,
      accessCode: '1234',
      displayName: 'Beto',
    );
    expect(joined.isSuccess, isTrue);
    await host
        .watchParticipants()
        .firstWhere((list) => list.length == 2)
        .timeout(const Duration(seconds: 5));

    final guestClosed = guest
        .watchStatus()
        .firstWhere((status) => status != const RoomStatus.connected())
        .timeout(const Duration(seconds: 5));

    await host.leaveRoom();
    await cloud.hostClosed.future.timeout(const Duration(seconds: 5));

    expect(cloud.hostCloseCodes.first, CloudRelayDataSource.closedCloseCode);
    expect(cloud.hostCloseCodes.first, 4001);
    expect(cloud.envelopes.where(_isRoomClosed), hasLength(1));
    expect(await guestClosed, const RoomStatus.closed(reason: 'host_closed'));
  });

  test(
    'AC1: handing an internet room over does not close it with 4001',
    () async {
      final room = (await host.createRoom(
        name: 'Ruta',
        accessCode: '1234',
        displayName: 'Ana',
        reach: RoomReach.internet,
      )).dataOrNull!;
      await guest.joinInternetRoom(
        internetId: room.internetId!,
        accessCode: '1234',
        displayName: 'Beto',
      );
      await guest
          .watchSuccession()
          .firstWhere(
            (RoomSuccession? s) =>
                s?.members.length == 2 && s?.hostSecret != null,
          )
          .timeout(const Duration(seconds: 5));

      expect(
        (await host.handOver(guest.localParticipantId!)).isSuccess,
        isTrue,
      );
      await cloud.hostClosed.future.timeout(const Duration(seconds: 5));

      expect(cloud.hostCloseCodes.first, isNot(4001));
      expect(cloud.envelopes.where(_isRoomClosed), isEmpty);
    },
  );
}

/// Interfaz de red de mentira (datos móviles) para quien puede tomar la frecu.
class _Interface implements NetworkInterface {
  _Interface(this.name);

  @override
  final String name;

  @override
  int get index => 0;

  @override
  List<InterfaceAddress> get addresses => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
