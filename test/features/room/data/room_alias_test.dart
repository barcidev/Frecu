// AC5: CUANDO la app comparte o muestra el enlace de una frecu por internet que ya tiene alias ENTONCES usa `https://join.frecu.app/<alias>#<código>`. El texto compartido es «Únete a mi frecu «<nombre>» en Frecu: join.frecu.app/<alias>#<código>» (y su versión en inglés), y bajo «Compartir enlace» se lee `join.frecu.app/<alias>`. Para eso, el relé del anfitrión guarda el alias que manda el Worker en el estado de la frecu y le publica `room_info` con el nombre y la nota al conectar y al reconectar. Sin alias todavía, la app usa el enlace largo de hoy y no muestra enlace.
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
import 'package:frecu/features/room/domain/entities/room_note.dart';
import 'package:frecu/features/room/domain/entities/room_reach.dart';
import 'package:frecu/features/room/domain/repositories/room_alias_source.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_web_socket/shelf_web_socket.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Mensaje de contrato compartido con las pruebas del Worker.
String _fixture(String name) =>
    File('cloud/test/fixtures/protocolo/$name').readAsStringSync();

/// Punto de encuentro falso: al conectar el anfitrión le manda [welcome]
/// (el sobre `alias` del contrato) y guarda lo que el anfitrión le manda.
class _Cloud {
  _Cloud(this.welcome);

  /// Lo que manda al anfitrión al conectar, si algo.
  final String? welcome;

  HttpServer? _server;
  WebSocketChannel? host;
  int connections = 0;
  final List<Map<String, dynamic>> received = [];

  int get port => _server!.port;

  CloudConfig get config => CloudConfig('http://127.0.0.1:$port');

  Uri get hostUri => Uri.parse('ws://127.0.0.1:$port/rooms/r/host');

  List<Map<String, dynamic>> get roomInfos => [
    for (final m in received)
      if (m['t'] == 'room_info') m,
  ];

  Future<void> start() async {
    _server = await shelf_io.serve(
      webSocketHandler((WebSocketChannel channel, String? _) {
        connections++;
        host = channel;
        channel.stream.listen(
          (data) =>
              received.add(jsonDecode(data as String) as Map<String, dynamic>),
        );
        if (welcome case final message?) channel.sink.add(message);
      }),
      '127.0.0.1',
      0,
    );
  }

  Future<void> dropHost() async => host?.sink.close();

  Future<void> stop() async => _server?.close(force: true);
}

Future<void> _until(bool Function() done) async {
  final deadline = DateTime.now().add(const Duration(seconds: 5));
  while (!done()) {
    if (DateTime.now().isAfter(deadline)) {
      throw TimeoutException('condition not met');
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  group('relay', () {
    late _Cloud cloud;
    late CloudRelayDataSource relay;

    Future<void> open(String? welcome) async {
      cloud = _Cloud(welcome);
      await cloud.start();
      relay = CloudRelayDataSource(
        reconnectBaseDelay: const Duration(milliseconds: 20),
        maxReconnectDelay: const Duration(milliseconds: 40),
        networkWatcher: NetworkReturnWatcher(interfaces: () async => []),
      )..roomInfo = () => (name: 'Ruta del domingo', note: 16);
    }

    tearDown(() async {
      await relay.dispose();
      await cloud.stop();
    });

    test('AC5: the host relay keeps the alias the Worker sends', () async {
      await open(_fixture('alias.json'));
      final changes = <String?>[];
      relay.aliasChanges.listen(changes.add);

      await relay.start(cloud.hostUri, onGuest: (_) {});
      await _until(() => relay.alias != null);

      expect(relay.alias, '7KQ2X9');
      expect(changes, ['7KQ2X9']);

      await relay.stop();
      expect(relay.alias, isNull);
      await _until(() => changes.length == 2);
      expect(changes.last, isNull);
    });

    test('AC5: an alias with the wrong shape is ignored', () async {
      await open(jsonEncode({'t': 'alias', 'alias': 'abc'}));

      await relay.start(cloud.hostUri, onGuest: (_) {});
      await _until(() => cloud.roomInfos.isNotEmpty);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(relay.alias, isNull);
    });

    test('AC5: the relay publishes room_info on connect and on reconnect, as '
        'in the contract', () async {
      await open(_fixture('alias.json'));

      await relay.start(cloud.hostUri, onGuest: (_) {});
      await _until(() => cloud.roomInfos.length == 1);

      expect(cloud.roomInfos.single, jsonDecode(_fixture('room_info.json')));

      await cloud.dropHost();
      await _until(() => cloud.connections == 2 && cloud.roomInfos.length == 2);

      expect(cloud.roomInfos.last, jsonDecode(_fixture('room_info.json')));
      await _until(() => relay.alias != null);
      expect(relay.alias, '7KQ2X9');
    });

    test(
      'AC5: room_info leaves out an empty name and a missing note',
      () async {
        await open(null);
        relay.roomInfo = () => (name: '  ', note: null);

        await relay.start(cloud.hostUri, onGuest: (_) {});
        await _until(() => cloud.roomInfos.isNotEmpty);

        expect(cloud.roomInfos.single, {'t': 'room_info'});
      },
    );
  });

  group('repository', () {
    late _Cloud cloud;
    late RoomRepositoryImpl host;

    setUp(() async {
      cloud = _Cloud(_fixture('alias.json'));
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
    });

    tearDown(() async {
      await host.dispose();
      await cloud.stop();
    });

    test('AC5: an internet room gets the Worker alias and publishes its name '
        'and note', () async {
      final RoomAliasSource source = host;
      final aliases = <String?>[];
      source.watchAlias().listen(aliases.add);

      final result = await host.createRoom(
        name: 'Ruta del domingo',
        accessCode: '4827',
        displayName: 'Ana',
        note: const RoomNote(semitone: 16),
        reach: RoomReach.internet,
      );
      expect(result.isSuccess, isTrue);
      await _until(() => aliases.contains('7KQ2X9'));
      await _until(() => cloud.roomInfos.isNotEmpty);

      expect(cloud.roomInfos.single, jsonDecode(_fixture('room_info.json')));

      await host.leaveRoom();
      await _until(() => aliases.last == null);
    });

    test('AC5: a local room has no alias and opens no relay', () async {
      final result = await host.createRoom(
        name: 'Ruta',
        accessCode: '4827',
        displayName: 'Ana',
      );

      expect(result.dataOrNull!.alias, isNull);
      expect(await host.watchAlias().first, isNull);
      expect(cloud.connections, 0);
      await host.leaveRoom();
    });
  });
}
