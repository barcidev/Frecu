// Señalización local por TLS (protocolo 2): CUANDO el anfitrión abre la
// frecu con su certificado ENTONCES solo entra quien lo comprueba (con la
// huella de la invitación o, sin ella, la primera que ve: TOFU); un cliente
// sin TLS o con otra huella no llega a mandar el `join`; y la huella que cada
// teléfono manda en su `join` llega a todos en `room_state`, para seguir al
// que tome la frecu.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/core/network/tls_identity.dart';
import 'package:frecu/features/room/data/datasources/signaling_client_datasource.dart';
import 'package:frecu/features/room/data/datasources/signaling_server_datasource.dart';
import 'package:frecu/features/room/data/models/signaling_message.dart';
import 'package:frecu/features/room/domain/entities/room_reach.dart';
import 'package:frecu/features/room/domain/entities/room_succession.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

Future<void> _until(bool Function() condition) async {
  final deadline = DateTime.now().add(const Duration(seconds: 5));
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) fail('Timed out');
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

class _Peer {
  _Peer() {
    _sub = client.messages.listen(received.add);
  }

  final SignalingClientDataSource client = SignalingClientDataSource();
  final List<SignalingMessage> received = [];
  late final StreamSubscription<SignalingMessage> _sub;

  String get id =>
      received.whereType<SignalingWelcomeMessage>().map((m) => m.peerId).first;

  RoomSuccession? get state => received
      .whereType<SignalingRoomStateMessage>()
      .map((m) => m.state)
      .lastOrNull;

  Future<void> close() async {
    await _sub.cancel();
    await client.dispose();
  }
}

void main() {
  late TlsIdentity host;
  late SignalingServerDataSource server;
  final peers = <_Peer>[];

  setUpAll(() async => host = await TlsIdentity.generate());

  setUp(() async {
    server =
        SignalingServerDataSource(
            tlsHandshakeTimeout: const Duration(seconds: 1),
          )
          ..succession.configure(
            reach: RoomReach.local,
            hostOwnsNetwork: false,
            hostAddress: '127.0.0.1',
          );
    await server.start(
      accessCode: '4821',
      roomName: 'Ruta 40',
      host: '127.0.0.1',
      port: 0,
      tls: host,
    );
  });

  tearDown(() async {
    for (final peer in peers) {
      await peer.close();
    }
    peers.clear();
    await server.dispose();
  });

  Uri local() => Uri(scheme: 'wss', host: '127.0.0.1', port: server.port);

  /// Une a [name] con la huella [pin] (nula: TOFU) y anuncia la suya, [own].
  Future<_Peer> join(String name, {String? pin, String? own}) async {
    final peer = _Peer();
    peers.add(peer);
    await peer.client.connect(local(), pin: pin);
    peer.client.send(
      SignalingMessage.join(displayName: name, accessCode: '4821', pin: own),
    );
    await _until(() => peer.received.any((m) => m is SignalingWelcomeMessage));
    return peer;
  }

  test('expone la huella de su certificado', () {
    expect(server.tlsPin, host.pin);
  });

  test('con la huella de la invitación entra; su huella y la del anfitrión '
      'llegan a todos en room_state', () async {
    final andres = await join('Andrés', pin: host.pin, own: host.pin);
    final ana = await TlsIdentity.generate();
    final guest = await join('Ana', pin: host.pin, own: ana.pin);
    expect(guest.client.serverPin, host.pin);

    await _until(() => (andres.state?.members.length ?? 0) == 2);
    final pins = {
      for (final member in andres.state!.members)
        member.displayName: member.pin,
    };
    expect(pins, {'Andrés': host.pin, 'Ana': ana.pin});
  });

  test(
    'sin huella (mDNS o IP) entra y conoce la del anfitrión (TOFU)',
    () async {
      final guest = await join('Leo');
      expect(guest.client.serverPin, host.pin);
    },
  );

  test('una huella mal formada no se guarda en la sucesión', () async {
    final andres = await join('Andrés', pin: host.pin, own: host.pin);
    await join('Leo', pin: host.pin, own: 'no-es-una-huella');
    await _until(() => (andres.state?.members.length ?? 0) == 2);
    final leo = andres.state!.members.singleWhere(
      (m) => m.displayName == 'Leo',
    );
    expect(leo.pin, isNull);
  });

  test('con otra huella no conecta', () async {
    final other = await TlsIdentity.generate();
    final peer = _Peer();
    peers.add(peer);
    await expectLater(
      peer.client.connect(local(), pin: other.pin),
      throwsA(anything),
    );
    expect(server.participants, isEmpty);
  });

  test('un cliente sin TLS (ws) no llega a hablar con el servidor', () async {
    final channel = WebSocketChannel.connect(
      Uri(scheme: 'ws', host: '127.0.0.1', port: server.port),
    );
    await expectLater(channel.ready, throwsA(anything));
  });

  test('un socket que no completa el apretón TLS no bloquea el servidor y '
      'se cierra al vencer el plazo', () async {
    final silent = await Socket.connect(
      InternetAddress.loopbackIPv4,
      server.port,
    );
    addTearDown(silent.destroy);
    final closed = Completer<void>();
    silent.listen(
      (_) {},
      onDone: closed.complete,
      onError: (Object _) => closed.complete(),
    );

    final guest = await join('Sofi', pin: host.pin);
    expect(guest.client.serverPin, host.pin);
    await closed.future.timeout(const Duration(seconds: 5));
  });

  test(
    'por TLS, un mensaje de más de 64 KB también cierra el socket',
    () async {
      final andres = await join('Andrés', pin: host.pin, own: host.pin);
      final ana = await join('Ana', pin: host.pin);
      final closed = ana.client.connectionState.firstWhere((up) => !up);
      ana.client.send(
        SignalingMessage.offer(from: ana.id, to: andres.id, sdp: 'x' * 70000),
      );
      await closed.timeout(const Duration(seconds: 5));
      expect(andres.received.whereType<SignalingOfferMessage>(), isEmpty);
    },
  );

  test('una petición en claro (HTTP sin TLS) se cierra', () async {
    final plain = await Socket.connect(
      InternetAddress.loopbackIPv4,
      server.port,
    );
    addTearDown(plain.destroy);
    final closed = Completer<void>();
    plain
      ..listen(
        (_) {},
        onDone: closed.complete,
        onError: (Object _) => closed.complete(),
      )
      ..add('GET / HTTP/1.1\r\nHost: x\r\n\r\n'.codeUnits);
    await closed.future.timeout(const Duration(seconds: 5));
  });

  test('el invitado y el anfitrión hablan por el socket TLS en ambos '
      'sentidos (mensajes grandes incluidos)', () async {
    final andres = await join('Andrés', pin: host.pin, own: host.pin);
    final ana = await join('Ana', pin: host.pin);
    final big = 'x' * 60000;
    ana.client.send(
      SignalingMessage.offer(from: ana.id, to: andres.id, sdp: big),
    );
    await _until(
      () => andres.received.whereType<SignalingOfferMessage>().any(
        (m) => m.sdp == big && m.from == ana.id,
      ),
    );
    andres.client.send(
      SignalingMessage.answer(from: andres.id, to: ana.id, sdp: big),
    );
    await _until(
      () => ana.received.whereType<SignalingAnswerMessage>().any(
        (m) => m.sdp == big,
      ),
    );
  });
}
