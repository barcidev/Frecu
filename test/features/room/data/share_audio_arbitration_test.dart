// AC6: CUANDO alguien empieza a compartir ENTONCES el anfitrión lo reparte a los demás con su id; CUANDO otra persona ya comparte ENTONCES no lo reparte y le devuelve a quien lo pidió el `share_audio` de quien comparte.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/room/data/datasources/signaling_client_datasource.dart';
import 'package:frecu/features/room/data/datasources/signaling_server_datasource.dart';
import 'package:frecu/features/room/data/models/signaling_message.dart';

/// Un participante conectado al servidor, con todo lo que recibe.
class _Peer {
  _Peer(this.client) {
    _sub = client.messages.listen(received.add);
  }

  final SignalingClientDataSource client;
  final List<SignalingMessage> received = [];
  late final StreamSubscription<SignalingMessage> _sub;
  String? id;

  List<SignalingShareAudioMessage> get shares =>
      received.whereType<SignalingShareAudioMessage>().toList();

  void share({required bool active}) =>
      client.send(SignalingMessage.shareAudio(peerId: id!, active: active));

  Future<void> close() async {
    await _sub.cancel();
    await client.dispose();
  }
}

void main() {
  late SignalingServerDataSource server;
  final peers = <_Peer>[];

  setUp(() => server = SignalingServerDataSource());

  tearDown(() async {
    for (final peer in peers) {
      await peer.close();
    }
    peers.clear();
    await server.dispose();
  });

  Future<void> start() => server.start(
    accessCode: '4821',
    roomName: 'Ruta 40',
    host: '127.0.0.1',
    port: 0,
  );

  /// Espera hasta [limit] a que [peer] reciba [count] `share_audio`.
  Future<List<SignalingShareAudioMessage>> shares(
    _Peer peer,
    int count, {
    Duration limit = const Duration(seconds: 3),
  }) async {
    final deadline = DateTime.now().add(limit);
    while (DateTime.now().isBefore(deadline)) {
      if (peer.shares.length >= count) return peer.shares;
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    throw TimeoutException('${peer.id} got ${peer.shares.length} of $count');
  }

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 250));

  Future<_Peer> join(String name) async {
    final peer = _Peer(SignalingClientDataSource());
    peers.add(peer);
    await peer.client.connect(Uri.parse('ws://127.0.0.1:${server.port}'));
    peer.client.send(
      SignalingMessage.join(displayName: name, accessCode: '4821'),
    );
    final deadline = DateTime.now().add(const Duration(seconds: 3));
    while (peer.id == null && DateTime.now().isBefore(deadline)) {
      final welcome = peer.received.whereType<SignalingWelcomeMessage>();
      if (welcome.isNotEmpty) peer.id = welcome.first.peerId;
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(peer.id, isNotNull);
    return peer;
  }

  test('AC6: con otra persona compartiendo, el anfitrión no reparte el '
      'share_audio y le devuelve el de quien comparte', () async {
    await start();
    final ana = await join('Ana');
    final leo = await join('Leo');
    final sofi = await join('Sofi');

    ana.share(active: true);
    expect((await shares(sofi, 1)).single.peerId, ana.id);
    expect((await shares(leo, 1)).single.peerId, ana.id);

    leo.share(active: true);
    final toLeo = await shares(leo, 2);
    expect(toLeo.last.peerId, ana.id);
    expect(toLeo.last.active, isTrue);
    await settle();

    expect(sofi.shares, hasLength(1));
    expect(ana.shares, isEmpty);
  });

  test('AC6: cuando quien comparte se detiene, se reparte su active false y '
      'otra persona puede compartir', () async {
    await start();
    final ana = await join('Ana');
    final leo = await join('Leo');
    final sofi = await join('Sofi');

    ana.share(active: true);
    await shares(sofi, 1);
    ana.share(active: false);
    final stopped = (await shares(sofi, 2)).last;
    expect(stopped.peerId, ana.id);
    expect(stopped.active, isFalse);

    leo.share(active: true);
    final toSofi = (await shares(sofi, 3)).last;
    expect(toSofi.peerId, leo.id);
    expect(toSofi.active, isTrue);
    expect((await shares(ana, 1)).single.peerId, leo.id);
  });

  test('AC6: un active false de quien no comparte se ignora', () async {
    await start();
    final ana = await join('Ana');
    final leo = await join('Leo');
    final sofi = await join('Sofi');

    ana.share(active: true);
    await shares(sofi, 1);
    leo.share(active: false);
    await settle();

    expect(sofi.shares, hasLength(1));
    expect(ana.shares, isEmpty);

    leo.share(active: true);
    expect((await shares(leo, 2)).last.peerId, ana.id);
  });

  test('AC6: quien comparte puede reenviar su share_audio, y al salir deja '
      'compartir a otra persona', () async {
    await start();
    final ana = await join('Ana');
    final leo = await join('Leo');
    final sofi = await join('Sofi');

    ana.share(active: true);
    await shares(sofi, 1);
    ana.share(active: true);
    expect((await shares(sofi, 2)).last.peerId, ana.id);

    ana.client.send(const SignalingMessage.leave());
    final deadline = DateTime.now().add(const Duration(seconds: 3));
    while (server.participants.any((p) => p.id == ana.id) &&
        DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }

    leo.share(active: true);
    final toSofi = (await shares(sofi, 3)).last;
    expect(toSofi.peerId, leo.id);
    expect(toSofi.active, isTrue);
  });
}
