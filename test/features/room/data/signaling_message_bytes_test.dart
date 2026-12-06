// A7: CUANDO un cliente de la red local manda un mensaje de más de 64 KB
// ENTONCES el servidor cierra el socket al leer la cabecera de la trama, sin
// recibir el mensaje entero, también si llega en fragmentos; los mensajes
// válidos (hasta 64 KB) siguen pasando.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/room/data/datasources/guarded_web_socket.dart';
import 'package:frecu/features/room/data/datasources/signaling_server_datasource.dart';
import 'package:frecu/features/room/data/models/signaling_message.dart';

/// Cabecera de una trama de cliente (con máscara) con [length] bytes.
Uint8List frameHeader({
  required int opcode,
  required int length,
  bool fin = true,
}) {
  final bytes = BytesBuilder()..addByte((fin ? 0x80 : 0) | opcode);
  if (length < 126) {
    bytes.addByte(0x80 | length);
  } else if (length < 65536) {
    bytes
      ..addByte(0x80 | 126)
      ..add([length >> 8, length & 0xff]);
  } else {
    bytes.addByte(0x80 | 127);
    for (var shift = 56; shift >= 0; shift -= 8) {
      bytes.addByte((length >> shift) & 0xff);
    }
  }
  bytes.add([0, 0, 0, 0]); // máscara nula: el contenido va tal cual
  return bytes.takeBytes();
}

/// Trama completa de cliente con [payload].
Uint8List frame(int opcode, List<int> payload, {bool fin = true}) =>
    Uint8List.fromList([
      ...frameHeader(opcode: opcode, length: payload.length, fin: fin),
      ...payload,
    ]);

void main() {
  const max = SignalingServerDataSource.maxMessageBytes;

  group('WebSocketFrameGuard', () {
    test('corta en la cabecera de una trama de más de 64 KB', () {
      final guard = WebSocketFrameGuard(maxMessageBytes: max);
      expect(guard.accept(frameHeader(opcode: 1, length: max + 1)), isFalse);
      expect(guard.violated, isTrue);
    });

    test('corta un largo de 8 bytes enorme sin desbordar', () {
      final guard = WebSocketFrameGuard(maxMessageBytes: max);
      expect(
        guard.accept(
          Uint8List.fromList([0x81, 0xff, 0x7f, 0xff, 0xff, 0xff, 0, 0, 0, 0]),
        ),
        isFalse,
      );
    });

    test('suma los fragmentos de un mensaje y corta al pasarse', () {
      final guard = WebSocketFrameGuard(maxMessageBytes: max);
      final half = List.filled(max ~/ 2, 0x61);
      expect(guard.accept(frame(1, half, fin: false)), isTrue);
      expect(guard.accept(frame(0, half, fin: false)), isTrue);
      // Un ping en medio de un mensaje no cuenta.
      expect(guard.accept(frame(9, [1, 2, 3])), isTrue);
      expect(guard.accept(frameHeader(opcode: 0, length: 1)), isFalse);
    });

    test('cada mensaje empieza de cero tras su FIN', () {
      final guard = WebSocketFrameGuard(maxMessageBytes: max);
      final full = List.filled(max, 0x61);
      for (var i = 0; i < 3; i++) {
        expect(guard.accept(frame(1, full)), isTrue);
      }
    });

    test('acepta tramas partidas en trozos de cualquier tamaño', () {
      final guard = WebSocketFrameGuard(maxMessageBytes: max);
      final bytes = [
        ...frame(1, List.filled(300, 0x61)),
        ...frame(1, List.filled(70000 ~/ 2, 0x61), fin: false),
        ...frame(0, List.filled(70000 ~/ 2, 0x61)),
      ];
      // 70 000 bytes en un mensaje fragmentado: pasa del tope.
      var ok = true;
      for (var i = 0; i < bytes.length && ok; i += 7) {
        ok = guard.accept(bytes.sublist(i, min(i + 7, bytes.length)));
      }
      expect(ok, isFalse);
    });

    test('rechaza tramas sin máscara, con bits reservados o de control '
        'largas', () {
      expect(
        WebSocketFrameGuard(maxMessageBytes: max).accept([0x81, 0x05]),
        isFalse,
      );
      expect(
        WebSocketFrameGuard(maxMessageBytes: max).accept([0xc1, 0x85]),
        isFalse,
      );
      expect(
        WebSocketFrameGuard(maxMessageBytes: max)
            .accept(frameHeader(opcode: 9, length: 126)),
        isFalse,
      );
    });
  });

  group('servidor local', () {
    late SignalingServerDataSource server;

    setUp(() async {
      server = SignalingServerDataSource();
      await server.start(accessCode: '4821', host: '127.0.0.1', port: 0);
    });

    tearDown(() => server.dispose());

    /// Abre un socket y hace la subida a WebSocket a mano.
    Future<(Socket, Stream<List<int>>)> upgrade() async {
      final socket = await Socket.connect('127.0.0.1', server.port);
      final incoming = socket.asBroadcastStream();
      final handshake = Completer<void>();
      final buffer = StringBuffer();
      final sub = incoming.listen((data) {
        buffer.write(latin1.decode(data));
        if (buffer.toString().contains('\r\n\r\n') && !handshake.isCompleted) {
          handshake.complete();
        }
      });
      socket.write(
        'GET / HTTP/1.1\r\n'
        'Host: 127.0.0.1:${server.port}\r\n'
        'Upgrade: websocket\r\n'
        'Connection: Upgrade\r\n'
        'Sec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==\r\n'
        'Sec-WebSocket-Version: 13\r\n\r\n',
      );
      await handshake.future.timeout(const Duration(seconds: 3));
      await sub.cancel();
      expect(buffer.toString(), startsWith('HTTP/1.1 101'));
      return (socket, incoming);
    }

    test('cierra el socket con solo la cabecera de un mensaje de más de '
        '64 KB', () async {
      final (socket, incoming) = await upgrade();
      final closed = Completer<void>();
      incoming.listen(
        (_) {},
        onDone: closed.complete,
        onError: (Object _) {
          if (!closed.isCompleted) closed.complete();
        },
      );
      socket.add(frameHeader(opcode: 1, length: max + 1));
      await socket.flush();
      await closed.future.timeout(const Duration(seconds: 3));
      socket.destroy();
    });

    test('cierra el socket a mitad de un mensaje fragmentado de más de '
        '64 KB', () async {
      final (socket, incoming) = await upgrade();
      final closed = Completer<void>();
      incoming.listen(
        (_) {},
        onDone: closed.complete,
        onError: (Object _) {
          if (!closed.isCompleted) closed.complete();
        },
      );
      final piece = List.filled(20 * 1024, 0x61);
      socket
        ..add(frame(1, piece, fin: false))
        ..add(frame(0, piece, fin: false))
        ..add(frame(0, piece, fin: false))
        ..add(frameHeader(opcode: 0, length: piece.length, fin: false));
      await socket.flush();
      await closed.future.timeout(const Duration(seconds: 3));
      socket.destroy();
    });

    test('deja pasar un mensaje de casi 64 KB y luego el join', () async {
      final socket = await WebSocket.connect('ws://127.0.0.1:${server.port}');
      final welcome = Completer<String>();
      socket.listen((data) {
        if (data is String && data.contains('"welcome"')) {
          welcome.complete(data);
        }
      });
      final pad = 'a' * (max - 64);
      final big = '{"type":"ping","timestamp":1,"pad":"$pad"}';
      expect(utf8.encode(big).length, lessThanOrEqualTo(max));
      socket
        ..add(big)
        ..add(
          '{"type":"join","displayName":"Ana","accessCode":"4821",'
          '"protocolVersion":$signalingProtocolVersion}',
        );
      await welcome.future.timeout(const Duration(seconds: 3));
      await socket.close();
    });
  });

  test('por el relé, un mensaje de más de 64 KB en UTF-8 (aunque tenga '
      'menos caracteres) cierra la conexión', () async {
    final server = SignalingServerDataSource();
    addTearDown(server.dispose);
    await server.start(accessCode: '4821', host: '127.0.0.1', port: 0);
    final conn = _StubConnection();
    server.accept(conn);
    final text = 'ñ' * (max ~/ 2 + 1);
    expect(text.length, lessThan(max));
    conn.controller.add(text);
    await pumpEventQueue();
    expect(conn.closed, isTrue);
  });
}

class _StubConnection implements SignalingConnection {
  final StreamController<Object?> controller = StreamController<Object?>();
  bool closed = false;

  @override
  Stream<Object?> get incoming => controller.stream;

  @override
  String? get remoteKey => 'relay-1';

  @override
  bool get remote => true;

  @override
  bool get web => false;

  @override
  void send(String data) {}

  @override
  void admit() {}

  @override
  Future<void> close() async {
    closed = true;
    await controller.close();
  }
}
