// AC1: CUANDO una conexión al servidor no envía un `join` aceptado dentro de `joinTimeout` (10 s por defecto, configurable en el constructor) ENTONCES el servidor la cierra, aunque haya enviado otros mensajes antes; antes del plazo sigue abierta.
// AC2: CUANDO una conexión envía un `join` aceptado antes del plazo ENTONCES sigue abierta pasado el plazo y su participante sigue en la frecu.
// AC3: CUANDO se detiene el servidor (`stop`) con conexiones que aún no enviaron `join` ENTONCES las cierra y cancela sus plazos.
import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/room/data/datasources/signaling_server_datasource.dart';
import 'package:frecu/features/room/data/models/signaling_message.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Un socket crudo contra el servidor, con lo que recibe y si se cerró.
class _Socket {
  _Socket(this.channel) {
    channel.stream.listen(
      (data) {
        final message = SignalingMessage.tryDecode(data);
        if (message != null) received.add(message);
      },
      onDone: _markClosed,
      onError: (Object _) => _markClosed(),
    );
  }

  final WebSocketChannel channel;
  final List<SignalingMessage> received = [];
  final Completer<void> _closed = Completer<void>();

  bool get isClosed => _closed.isCompleted;

  void _markClosed() {
    if (!_closed.isCompleted) _closed.complete();
  }

  void send(SignalingMessage message) =>
      channel.sink.add(jsonEncode(message.toJson()));

  /// Si se cierra antes de [limit].
  Future<bool> closesWithin(Duration limit) async {
    try {
      await _closed.future.timeout(limit);
      return true;
    } on TimeoutException {
      return false;
    }
  }
}

void main() {
  late SignalingServerDataSource server;
  final sockets = <_Socket>[];

  tearDown(() async {
    for (final socket in sockets) {
      await socket.channel.sink.close();
    }
    sockets.clear();
    await server.dispose();
  });

  Future<void> start({Duration? joinTimeout}) async {
    server = joinTimeout == null
        ? SignalingServerDataSource()
        : SignalingServerDataSource(joinTimeout: joinTimeout);
    await server.start(accessCode: '4821', host: '127.0.0.1', port: 0);
  }

  Future<_Socket> connect() async {
    final channel = WebSocketChannel.connect(
      Uri.parse('ws://127.0.0.1:${server.port}'),
    );
    await channel.ready;
    final socket = _Socket(channel);
    sockets.add(socket);
    return socket;
  }

  test('AC1: una conexión sin join se cierra al vencer el plazo, aunque '
      'mande otros mensajes', () async {
    await start(joinTimeout: const Duration(milliseconds: 600));
    final stranger = await connect();

    stranger.send(const SignalingMessage.ping(timestamp: 1));
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(stranger.isClosed, isFalse);

    expect(await stranger.closesWithin(const Duration(seconds: 3)), isTrue);
    expect(server.participants, isEmpty);
  });

  test('AC2: una conexión con su join aceptado sigue abierta pasado el '
      'plazo', () async {
    await start(joinTimeout: const Duration(milliseconds: 300));
    final ana = await connect();

    ana.send(
      const SignalingMessage.join(displayName: 'Ana', accessCode: '4821'),
    );
    final deadline = DateTime.now().add(const Duration(seconds: 3));
    while (ana.received.whereType<SignalingWelcomeMessage>().isEmpty &&
        DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(ana.received.whereType<SignalingWelcomeMessage>(), hasLength(1));

    expect(
      await ana.closesWithin(const Duration(milliseconds: 900)),
      isFalse,
    );
    expect(server.participants.map((p) => p.displayName), ['Ana']);
  });

  test('AC3: al detenerse, el servidor cierra las conexiones que aún no '
      'mandaron join', () async {
    await start();
    final stranger = await connect();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(stranger.isClosed, isFalse);

    await server.stop();

    expect(await stranger.closesWithin(const Duration(seconds: 3)), isTrue);
  });
}
