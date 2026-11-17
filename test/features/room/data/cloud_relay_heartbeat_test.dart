// AC1: CUANDO la conexión del relé del anfitrión con la nube queda medio abierta (ningún byte pasa en ningún sentido, sin cierre) ENTONCES el relé lo detecta por latido en pocos segundos, avisa que se desconectó y vuelve a conectar con la nube.
// AC2: CUANDO la conexión del relé está sana ENTONCES el latido no la corta: sigue conectado sin reconexiones.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/core/network/network_return.dart';
import 'package:frecu/features/room/data/datasources/cloud_relay_datasource.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_web_socket/shelf_web_socket.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Punto de encuentro falso: acepta el relé del anfitrión y cuenta cuántos
/// aceptó.
class _Cloud {
  HttpServer? _server;

  /// Relés aceptados.
  int accepted = 0;

  int get port => _server!.port;

  Future<void> start() async {
    _server = await shelf_io.serve(_handle, '127.0.0.1', 0);
  }

  FutureOr<Response> _handle(Request request) =>
      webSocketHandler((WebSocketChannel channel, String? _) {
        accepted++;
        channel.stream.listen((_) {});
      })(request);

  Future<void> stop() async => _server?.close(force: true);
}

/// Proxy TCP entre el relé y la nube. Con [freeze] deja de pasar bytes en
/// los dos sentidos sin cerrar nada: la conexión queda medio abierta. Las
/// conexiones nuevas pasan normal.
class _Proxy {
  _Proxy(this._target);

  final int _target;
  ServerSocket? _server;
  final List<_Pipe> _pipes = [];

  int get port => _server!.port;

  Future<void> start() async {
    _server = await ServerSocket.bind('127.0.0.1', 0);
    _server!.listen((client) async {
      final upstream = await Socket.connect('127.0.0.1', _target);
      _pipes.add(_Pipe(client, upstream));
    });
  }

  /// Congela las conexiones abiertas hasta ahora.
  void freeze() {
    for (final pipe in _pipes) {
      pipe.frozen = true;
    }
  }

  Future<void> stop() async {
    await _server?.close();
    for (final pipe in _pipes) {
      pipe.destroy();
    }
  }
}

/// Una conexión del proxy: pasa los bytes mientras no esté congelada.
class _Pipe {
  _Pipe(this._client, this._upstream) {
    _client.listen((data) {
      if (!frozen) _upstream.add(data);
    }, onError: (Object _) {});
    _upstream.listen((data) {
      if (!frozen) _client.add(data);
    }, onError: (Object _) {});
  }

  final Socket _client;
  final Socket _upstream;

  /// Si dejó de pasar bytes.
  bool frozen = false;

  void destroy() {
    _client.destroy();
    _upstream.destroy();
  }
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
  late _Cloud cloud;
  late _Proxy proxy;
  late CloudRelayDataSource relay;
  late List<bool> states;
  late StreamSubscription<bool> statesSub;

  setUp(() async {
    cloud = _Cloud();
    await cloud.start();
    proxy = _Proxy(cloud.port);
    await proxy.start();
    relay = CloudRelayDataSource(
      pingInterval: const Duration(milliseconds: 200),
      reconnectBaseDelay: const Duration(milliseconds: 20),
      maxReconnectDelay: const Duration(milliseconds: 40),
      networkWatcher: NetworkReturnWatcher(interfaces: () async => []),
    );
    states = [];
    statesSub = relay.connectionState.listen(states.add);
    await relay.start(
      Uri.parse('ws://127.0.0.1:${proxy.port}/rooms/r/host'),
      onGuest: (_) {},
    );
    expect(relay.isConnected, isTrue);
  });

  tearDown(() async {
    await statesSub.cancel();
    await relay.dispose();
    await proxy.stop();
    await cloud.stop();
  });

  test('AC1: a half-open relay is detected by the heartbeat and the relay '
      'reconnects', () async {
    await _until(() => cloud.accepted == 1);
    proxy.freeze();

    await _until(() => states.contains(false));
    await _until(() => cloud.accepted == 2 && relay.isConnected);
    expect(states, [true, false, true]);
  });

  test('AC2: a healthy relay keeps its connection across heartbeats', () async {
    await Future<void>.delayed(const Duration(seconds: 1));

    expect(relay.isConnected, isTrue);
    expect(cloud.accepted, 1);
    expect(states, isNot(contains(false)));
  });
}
