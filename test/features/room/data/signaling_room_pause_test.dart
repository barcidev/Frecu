// Código de 4 cifras: CUANDO llegan 15 códigos incorrectos en 60 s, de
// direcciones distintas, ENTONCES el anfitrión no acepta `join` nuevos
// durante 30 s, ni con el código correcto; quien vuelve a su lugar con su
// `sessionToken` sí entra, y el propio teléfono (loopback) también.
import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/room/data/datasources/signaling_server_datasource.dart';
import 'package:frecu/features/room/data/models/signaling_message.dart';

void main() {
  late SignalingServerDataSource server;
  late DateTime now;

  setUp(() async {
    now = DateTime(2026, 12, 6, 12);
    server = SignalingServerDataSource(
      clock: () => now,
      seatHold: const Duration(minutes: 5),
    );
    await server.start(accessCode: '4821', host: '127.0.0.1', port: 0);
  });

  tearDown(() => server.dispose());

  String join(String name, String code, {String? peerId, String? token}) =>
      jsonEncode({
        'type': 'join',
        'displayName': name,
        'accessCode': code,
        'protocolVersion': signalingProtocolVersion,
        'peerId': ?peerId,
        'sessionToken': ?token,
      });

  Future<_Stub> send(String ip, String message) async {
    final conn = _Stub(ip);
    server.accept(conn);
    conn.push(message);
    await pumpEventQueue();
    return conn;
  }

  bool welcomed(_Stub conn) => conn.sent.any((m) => m.contains('"welcome"'));

  Future<void> flood(int count) async {
    for (var i = 0; i < count; i++) {
      // Tres intentos por IP: el bloqueo por dirección (5) no llega.
      final conn = await send('10.0.0.${i ~/ 3 + 10}', join('X', '0000'));
      expect(conn.sent.last, contains('invalidAccessCode'));
    }
  }

  test(
    '15 códigos incorrectos de varias IP en 60 s pausan la frecu 30 s',
    () async {
      final host = await send('127.0.0.1', join('Ana', '4821'));
      expect(welcomed(host), isTrue);
      await flood(15);

      final late = await send('10.0.1.1', join('Bea', '4821'));
      expect(welcomed(late), isFalse);
      expect(late.sent.last, contains('invalidAccessCode'));

      now = now.add(const Duration(seconds: 31));
      final after = await send('10.0.1.1', join('Bea', '4821'));
      expect(welcomed(after), isTrue);
    },
  );

  test('14 códigos incorrectos no pausan la frecu', () async {
    await send('127.0.0.1', join('Ana', '4821'));
    await flood(14);
    final guest = await send('10.0.1.1', join('Bea', '4821'));
    expect(welcomed(guest), isTrue);
  });

  test('en pausa, quien vuelve a su lugar con su sessionToken entra', () async {
    await send('127.0.0.1', join('Ana', '4821'));
    final bea = await send('10.0.1.1', join('Bea', '4821'));
    final welcome = jsonDecode(
      bea.sent.firstWhere((m) => m.contains('"welcome"')),
    ) as Map<String, dynamic>;
    final peerId = welcome['peerId'] as String;
    final token = welcome['sessionToken'] as String;
    await bea.close();
    await pumpEventQueue();

    await flood(15);
    final stranger = await send('10.0.1.2', join('Ceci', '4821'));
    expect(welcomed(stranger), isFalse);

    final forged = await send(
      '10.0.1.3',
      join('Bea', '4821', peerId: peerId, token: 'f' * 32),
    );
    expect(welcomed(forged), isFalse);

    final back = await send(
      '10.0.1.1',
      join('Bea', '4821', peerId: peerId, token: token),
    );
    expect(welcomed(back), isTrue);
  });

  test('en pausa, el propio teléfono (loopback) entra', () async {
    await flood(15);
    final host = await send('127.0.0.1', join('Ana', '4821'));
    expect(welcomed(host), isTrue);
  });
}

class _Stub implements SignalingConnection {
  _Stub(this.remoteKey);

  final StreamController<Object?> _incoming = StreamController<Object?>();
  final List<String> sent = [];

  @override
  final String remoteKey;

  @override
  bool get remote => false;

  @override
  bool get web => false;

  @override
  Stream<Object?> get incoming => _incoming.stream;

  @override
  void send(String data) => sent.add(data);

  @override
  void admit() {}

  void push(String raw) {
    if (!_incoming.isClosed) _incoming.add(raw);
  }

  @override
  Future<void> close() async {
    if (!_incoming.isClosed) await _incoming.close();
  }
}
