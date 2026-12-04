// Tiempo gratis del audio compartido: sin Pro, el anfitrión cuenta el audio
// compartido de la frecu, pone `left` en cada `share_audio` (también a quien
// comparte) y, al acabarse, lo corta para todos con `active: false` y
// `left: 0`. Con Pro no hay `left` ni corte.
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

  var pro = false;
  setUp(() {
    pro = false;
    server = SignalingServerDataSource(
      unlimitedShare: () => pro,
      freeShare: const Duration(milliseconds: 600),
    );
  });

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

  test('sin Pro, el share_audio repartido lleva left, también de vuelta a '
      'quien comparte', () async {
    await start();
    final ana = await join('Ana');
    final leo = await join('Leo');

    ana.share(active: true);
    final toLeo = (await shares(leo, 1)).single;
    final toAna = (await shares(ana, 1)).single;
    expect(toLeo.peerId, ana.id);
    expect(toLeo.left, isNotNull);
    expect(toAna.peerId, ana.id);
    expect(toAna.active, isTrue);
    expect(toAna.left, isNotNull);
  });

  test(
    'al acabarse el tiempo, corta para todos con active false y left 0',
    () async {
      await start();
      final ana = await join('Ana');
      final leo = await join('Leo');

      ana.share(active: true);
      final toLeo = await shares(leo, 2);
      final toAna = await shares(ana, 2);
      expect(toLeo.last.active, isFalse);
      expect(toLeo.last.left, 0);
      expect(toLeo.last.peerId, ana.id);
      expect(toAna.last.active, isFalse);
      expect(toAna.last.left, 0);
    },
  );

  test('sin tiempo, a quien pide compartir le devuelve el aviso y no lo '
      'reparte', () async {
    await start();
    final ana = await join('Ana');
    final leo = await join('Leo');

    ana.share(active: true);
    await shares(leo, 2);

    leo.share(active: true);
    final toLeo = await shares(leo, 3);
    expect(toLeo.last.peerId, leo.id);
    expect(toLeo.last.active, isFalse);
    expect(toLeo.last.left, 0);
    await settle();
    expect(ana.shares, hasLength(2));
  });

  test('el tiempo se suma entre tramos: detenerse no lo reinicia', () async {
    await start();
    final ana = await join('Ana');
    final leo = await join('Leo');

    ana.share(active: true);
    final first = (await shares(leo, 1)).single.left!;
    await Future<void>.delayed(const Duration(milliseconds: 300));
    ana.share(active: false);
    await shares(leo, 2);

    ana.share(active: true);
    final again = (await shares(leo, 3)).last;
    expect(again.active, isTrue);
    expect(again.left, isNotNull);
    expect(again.left, lessThanOrEqualTo(first));
  });

  test('con Pro no hay left ni corte', () async {
    pro = true;
    await start();
    final ana = await join('Ana');
    final leo = await join('Leo');

    ana.share(active: true);
    final toLeo = (await shares(leo, 1)).single;
    expect(toLeo.left, isNull);
    await Future<void>.delayed(const Duration(milliseconds: 900));
    expect(leo.shares, hasLength(1));
    expect(ana.shares, isEmpty);
  });

  test(
    'si pasa a Pro antes del corte, reparte el share_audio sin límite',
    () async {
      await start();
      final ana = await join('Ana');
      final leo = await join('Leo');

      ana.share(active: true);
      await shares(leo, 1);
      pro = true;
      final after = (await shares(leo, 2)).last;
      expect(after.active, isTrue);
      expect(after.left, isNull);
    },
  );
}
