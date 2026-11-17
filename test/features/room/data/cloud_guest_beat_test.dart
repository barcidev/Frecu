// AC5: CUANDO un invitado de la app está conectado por internet ENTONCES manda `beat` cada 5 s y `ping` de aplicación cada 30 s una vez recibido el primer `beat_ack` (antes, `ping` cada 5 s); en la red local sigue con `ping` cada 5 s y sin `beat`.
// AC7: CUANDO un invitado por internet (app o web) deja de recibir todo mensaje 15 s ENTONCES se da por caído como hoy; CUANDO recibe `beat_ack` pero ningún mensaje del anfitrión en 45 s ENTONCES también.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/room/data/datasources/signaling_client_datasource.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_web_socket/shelf_web_socket.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Socket de invitado falso: saluda al abrir (como el `welcome`), responde
/// `beat_ack` si [ackBeats] (el Durable Object) y `pong` si [answerPings]
/// (el anfitrión). Anota lo que recibe.
class _FakeGuestSocket {
  _FakeGuestSocket({required this.ackBeats, this.answerPings = true});

  final bool ackBeats;
  final bool answerPings;
  final List<String> received = [];
  HttpServer? _server;

  int get port => _server!.port;

  int count(String type) => received
      .where((m) => (jsonDecode(m) as Map<String, dynamic>)['type'] == type)
      .length;

  Future<void> start() async {
    _server = await shelf_io.serve(
      (request) => webSocketHandler((WebSocketChannel channel, String? _) {
        channel.sink.add(jsonEncode({'type': 'pong', 'timestamp': 0}));
        channel.stream.listen((data) {
          final text = data as String;
          received.add(text);
          if (text == SignalingClientDataSource.beatSignal) {
            if (ackBeats) channel.sink.add(SignalingClientDataSource.beatAck);
            return;
          }
          final type = (jsonDecode(text) as Map<String, dynamic>)['type'];
          if (type == 'ping' && answerPings) {
            channel.sink.add(jsonEncode({'type': 'pong', 'timestamp': 0}));
          }
        });
      })(request),
      InternetAddress.loopbackIPv4,
      0,
    );
  }

  Future<void> stop() async => _server?.close(force: true);
}

SignalingClientDataSource _client() => SignalingClientDataSource(
  heartbeatInterval: const Duration(milliseconds: 50),
  peerTimeout: const Duration(milliseconds: 400),
  cloudPingInterval: const Duration(milliseconds: 300),
  hostSilenceTimeout: const Duration(milliseconds: 700),
  watchdogInterval: const Duration(milliseconds: 20),
);

Future<(_FakeGuestSocket, SignalingClientDataSource)> _connect({
  required bool ackBeats,
  bool answerPings = true,
  String path = '/rooms/0123456789abcdef0123456789abcdef/guest',
}) async {
  final server = _FakeGuestSocket(ackBeats: ackBeats, answerPings: answerPings);
  await server.start();
  addTearDown(server.stop);
  final client = _client();
  addTearDown(client.dispose);
  await client.connect(Uri.parse('ws://127.0.0.1:${server.port}$path'));
  return (server, client);
}

Future<void> _wait(int ms) => Future<void>.delayed(Duration(milliseconds: ms));

void main() {
  test('AC5: las cadenas del latido son las del Durable Object', () {
    expect(SignalingClientDataSource.beatSignal, '{"type":"beat"}');
    expect(SignalingClientDataSource.beatAck, '{"type":"beat_ack"}');
    expect(
      SignalingClientDataSource.defaultCloudPingInterval,
      const Duration(seconds: 30),
    );
    expect(
      SignalingClientDataSource.defaultHostSilenceTimeout,
      const Duration(seconds: 45),
    );
  });

  test(
    'AC5: por internet, con beat_ack, beat en cada latido y ping espaciado',
    () async {
      final (server, client) = await _connect(ackBeats: true);
      await _wait(1000);
      expect(client.isConnected, isTrue);
      expect(server.count('beat'), greaterThanOrEqualTo(10));
      // Un ping cada 300 ms (más el de antes del primer beat_ack, si lo hubo).
      expect(server.count('ping'), inInclusiveRange(2, 5));
    },
  );

  test(
    'AC5: en la red local no hay beat y el ping sigue en cada latido',
    () async {
      final (server, client) = await _connect(ackBeats: true, path: '/');
      await _wait(600);
      expect(client.isConnected, isTrue);
      expect(server.count('beat'), 0);
      expect(server.count('ping'), greaterThanOrEqualTo(8));
    },
  );

  test('AC5: sin beat_ack (Worker anterior) prueba el beat una vez y sigue '
      'con ping en cada latido', () async {
    final (server, client) = await _connect(ackBeats: false);
    await _wait(600);
    expect(client.isConnected, isTrue);
    expect(server.count('beat'), 1);
    expect(server.count('ping'), greaterThanOrEqualTo(8));
  });

  test(
    'AC7: con beat_ack pero sin nada del anfitrión, cae tras su plazo',
    () async {
      final (_, client) = await _connect(ackBeats: true, answerPings: false);
      final dropped = client.connectionState.firstWhere((up) => !up);
      final watch = Stopwatch()..start();
      await dropped.timeout(const Duration(seconds: 3));
      // No cae por los 400 ms sin nada (el beat_ack llega), sino por los 700 ms
      // sin el anfitrión.
      expect(watch.elapsedMilliseconds, greaterThanOrEqualTo(600));
      expect(client.isConnected, isFalse);
    },
  );

  test('AC7: sin ningún mensaje, cae como hoy por el plazo corto', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    // Un socket que abre y nunca responde.
    server.listen((request) async {
      final ws = await WebSocketTransformer.upgrade(request);
      ws.listen((_) {});
    });
    final client = _client();
    addTearDown(client.dispose);
    final dropped = client.connectionState.firstWhere((up) => !up);
    await client.connect(
      Uri.parse(
        'ws://127.0.0.1:${server.port}/rooms/0123456789abcdef0123456789abcdef/guest',
      ),
    );
    final watch = Stopwatch()..start();
    await dropped.timeout(const Duration(seconds: 3));
    expect(watch.elapsedMilliseconds, lessThan(650));
  });

  test('AC7: con beat_ack y los pong del anfitrión sigue conectado', () async {
    final (_, client) = await _connect(ackBeats: true);
    await _wait(1500);
    expect(client.isConnected, isTrue);
  });
}
