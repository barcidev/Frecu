// Compartir el audio del teléfono (épica compartir el audio, corte C4):
// CUANDO alguien empieza ENTONCES envía `share_audio` y ofrece un enlace de
// música aparte a cada persona, también a quien llega; CUANDO otra persona
// ya comparte ENTONCES deja de captar; CUANDO se detiene ENTONCES cierra y
// avisa; CUANDO la frecu reconecta ENTONCES calla la pista y al volver la
// retoma sin pedir permiso. Y (épica de fluidez, corte C7) CUANDO la frecu
// se cierra con el permiso abierto ENTONCES al concederlo no comparte, ni
// en la frecu siguiente.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/core/error/failure.dart';
import 'package:frecu/features/room/data/models/signaling_message.dart';
import 'package:frecu/features/room/domain/entities/participant.dart';
import 'package:frecu/features/room/domain/entities/room_status.dart';
import 'package:frecu/features/share_audio/data/models/share_audio_event.dart';
import 'package:frecu/features/share_audio/domain/entities/audio_share.dart';

import 'share_audio_fakes.dart';

void main() {
  setUpAll(ShareAudioHarness.registerFallbacks);

  late ShareAudioHarness h;

  setUp(() => h = ShareAudioHarness());
  tearDown(() => h.dispose());

  Future<void> startSharing() async {
    final result = await h.repository.start();
    expect(result.isSuccess, isTrue);
    await h.flush();
  }

  test('AC6, AC7: al compartir avisa con share_audio y ofrece a cada persona '
      'con Opus de música', () async {
    final shares = <AudioShare?>[];
    final sub = h.repository.watchShare().listen(shares.add);

    await startSharing();

    expect(h.capture.calls.first, 'start');
    final announce = h.sentOf<SignalingShareAudioMessage>();
    expect(announce, hasLength(1));
    expect(announce.single.active, isTrue);

    final offers = h.sentOf<SignalingShareOfferMessage>();
    expect(offers.map((o) => o.to).toSet(), {'peer_0', 'peer_2'});
    for (final offer in offers) {
      expect(offer.sdp, contains('stereo=1'));
      expect(offer.sdp, contains('sprop-stereo=1'));
      expect(offer.sdp, contains('maxaveragebitrate=96000'));
      expect(offer.sdp, contains('maxplaybackrate=48000'));
      expect(offer.sdp, contains('useinbandfec=1'));
      expect(h.capture.localOffers[offer.to], offer.sdp);
    }
    // Con los STUN y TURN de la voz.
    expect(h.capture.calls, contains('createOffer peer_0 1'));
    expect(h.sent.whereType<SignalingOfferMessage>(), isEmpty);

    expect(shares.last?.sharerId, 'peer_1');
    expect(shares.last?.mine, isTrue);
    await sub.cancel();
  });

  test('AC6: si se cancela el permiso no se comparte nada', () async {
    h.capture.grant = false;

    final result = await h.repository.start();

    expect(
      result.failureOrNull,
      const Failure.permissionDenied(permission: 'mediaProjection'),
    );
    expect(h.sent, isEmpty);
    expect(await h.repository.watchShare().first, isNull);
  });

  test('AC6: con otra persona compartiendo no se pide permiso', () async {
    h.incoming.add(
      const SignalingMessage.shareAudio(peerId: 'peer_2', active: true),
    );
    await h.flush();

    final result = await h.repository.start();

    expect(result.isFailure, isTrue);
    expect(h.capture.calls, isNot(contains('start')));
    expect(h.sent, isEmpty);
  });

  test('AC6: si el anfitrión devuelve el share_audio de otra persona, deja de '
      'captar sin avisar y la oye a ella', () async {
    await startSharing();
    h.sent.clear();

    h.incoming.add(
      const SignalingMessage.shareAudio(peerId: 'peer_2', active: true),
    );
    await h.flush();

    expect(h.capture.calls.last, 'stop');
    expect(h.sentOf<SignalingShareAudioMessage>(), isEmpty);
    final share = await h.repository.watchShare().first;
    expect(share?.sharerId, 'peer_2');
    expect(share?.mine, isFalse);
  });

  test('AC7: la respuesta se pone, los candidatos esperan a la respuesta y los '
      'propios salen como share_ice', () async {
    final listeners = <int>[];
    final sub = h.repository.watchListeners().listen(listeners.add);
    await startSharing();

    h.incoming.add(
      const SignalingMessage.shareIce(
        from: 'peer_2',
        to: 'peer_1',
        candidate: 'cand-early',
      ),
    );
    await h.flush();
    expect(h.capture.calls, isNot(contains('addIce peer_2 cand-early')));

    h.incoming.add(
      const SignalingMessage.shareAnswer(
        from: 'peer_2',
        to: 'peer_1',
        sdp: 'answer-2',
      ),
    );
    await h.flush();
    expect(h.capture.calls, contains('setRemoteAnswer peer_2 answer-2'));
    expect(h.capture.calls, contains('addIce peer_2 cand-early'));
    expect(listeners.last, 1);

    h.events.add(
      const ShareAudioEvent.ice(
        peerId: 'peer_2',
        candidate: 'cand-own',
        sdpMid: '0',
        sdpMLineIndex: 0,
      ),
    );
    await h.flush();
    final ice = h.sentOf<SignalingShareIceMessage>().single;
    expect(ice.to, 'peer_2');
    expect(ice.candidate, 'cand-own');
    expect(ice.sdpMid, '0');
    expect(ice.sdpMLineIndex, 0);
    expect(h.sent.whereType<SignalingIceMessage>(), isEmpty);
    await sub.cancel();
  });

  test(
    'AC7: quien llega mientras se comparte recibe share_audio y su oferta',
    () async {
      await startSharing();
      h.sent.clear();

      h.incoming.add(
        const SignalingMessage.peerJoined(
          participant: Participant(id: 'peer_3', displayName: 'Leo'),
        ),
      );
      await h.flush();

      expect(h.sentOf<SignalingShareAudioMessage>().single.active, isTrue);
      final offer = h.sentOf<SignalingShareOfferMessage>().single;
      expect(offer.to, 'peer_3');
      expect(offer.sdp, contains('stereo=1'));
    },
  );

  test('AC14: Detener cierra los enlaces y avisa con active: false', () async {
    await startSharing();
    h.sent.clear();

    await h.repository.stop();
    await h.flush();

    expect(h.capture.calls.last, 'stop');
    final stop = h.sentOf<SignalingShareAudioMessage>().single;
    expect(stop.active, isFalse);
    expect(await h.repository.watchShare().first, isNull);
  });

  test('AC14: el aviso de Android o «Detener» de la notificación (stopped) '
      'detienen igual', () async {
    await startSharing();
    h.sent.clear();

    h.events.add(const ShareAudioEvent.stopped());
    await h.flush();

    expect(h.sentOf<SignalingShareAudioMessage>().single.active, isFalse);
    expect(await h.repository.watchShare().first, isNull);
  });

  test('AC14: quien oye y se va cierra su enlace de envío', () async {
    await startSharing();

    h.incoming.add(const SignalingMessage.peerLeft(peerId: 'peer_2'));
    await h.flush();

    expect(h.capture.calls, contains('closePeer peer_2'));
    expect((await h.repository.watchShare().first)?.mine, isTrue);
  });

  test('AC14: al cerrarse la frecu se deja de compartir', () async {
    await startSharing();

    h.connected = false;
    h.rooms.status.add(const RoomStatus.closed(reason: 'host_left'));
    await h.flush();

    expect(h.capture.calls.last, 'stop');
    expect(await h.repository.watchShare().first, isNull);
  });

  test('AC15: al reconectar calla la pista y al volver la retoma, avisa y '
      'ofrece de nuevo sin pedir permiso', () async {
    await startSharing();
    h.sent.clear();

    h.connected = false;
    h.rooms.status.add(const RoomStatus.reconnecting(attempt: 1));
    await h.flush();
    expect(h.capture.calls.last, 'setSending false');

    h.connected = true;
    h.incoming.add(
      const SignalingMessage.welcome(
        peerId: 'peer_1',
        participants: [
          Participant(id: 'peer_0', displayName: 'Ana'),
          Participant(id: 'peer_1', displayName: 'Yo'),
          Participant(id: 'peer_2', displayName: 'Leo'),
        ],
      ),
    );
    h.rooms.status.add(const RoomStatus.connected());
    await h.flush();

    expect(h.capture.calls, contains('setSending true'));
    expect(h.capture.calls.where((c) => c == 'start'), hasLength(1));
    expect(h.sentOf<SignalingShareAudioMessage>().single.active, isTrue);
    expect(h.sentOf<SignalingShareOfferMessage>().map((o) => o.to).toSet(), {
      'peer_0',
      'peer_2',
    });
    expect((await h.repository.watchShare().first)?.mine, isTrue);
  });

  test('AC15: si se acaba la reconexión se detiene como en AC14', () async {
    await startSharing();

    h.connected = false;
    h.rooms.status
      ..add(const RoomStatus.reconnecting(attempt: 1))
      ..add(const RoomStatus.closed(reason: 'lost'));
    await h.flush();

    expect(h.capture.calls.last, 'stop');
    expect(await h.repository.watchShare().first, isNull);
  });

  test(
    'AC1: si la frecu se cierra con el permiso abierto, al concederlo '
    'suelta la captura y no comparte, tampoco en la frecu siguiente',
    () async {
      final permission = h.capture.permission = Completer<bool>();
      final starting = h.repository.start();
      await h.flush();

      h
        ..connected = false
        ..rooms.localId = null;
      h.rooms.status.add(const RoomStatus.closed(reason: 'user_left'));
      await h.flush();
      permission.complete(true);
      final result = await starting;
      await h.flush();

      expect(result.isFailure, isTrue);
      expect(h.capture.calls.last, 'stop');
      expect(h.sentOf<SignalingShareAudioMessage>(), isEmpty);
      expect(await h.repository.watchShare().first, isNull);

      // La frecu siguiente: nada se comparte sin pedirlo.
      h
        ..connected = true
        ..rooms.localId = 'peer_5';
      h.incoming.add(
        const SignalingMessage.welcome(
          peerId: 'peer_5',
          participants: [
            Participant(id: 'peer_4', displayName: 'Ana'),
            Participant(id: 'peer_5', displayName: 'Yo'),
          ],
        ),
      );
      h.rooms.status.add(const RoomStatus.connected());
      await h.flush();

      expect(h.capture.calls, isNot(contains('setSending true')));
      expect(h.capture.calls.where((c) => c == 'start'), hasLength(1));
      expect(h.sentOf<SignalingShareAudioMessage>(), isEmpty);
      expect(h.sentOf<SignalingShareOfferMessage>(), isEmpty);
      expect(await h.repository.watchShare().first, isNull);
    },
  );

  test('AC1: si al conceder el permiso la señalización no está conectada, '
      'suelta la captura y devuelve un fallo de red', () async {
    final permission = h.capture.permission = Completer<bool>();
    final starting = h.repository.start();
    await h.flush();

    h.connected = false;
    permission.complete(true);
    final result = await starting;
    await h.flush();

    expect(result.failureOrNull, const Failure.network());
    expect(h.capture.calls.last, 'stop');
    expect(h.sentOf<SignalingShareAudioMessage>(), isEmpty);
    expect(h.sentOf<SignalingShareOfferMessage>(), isEmpty);
    expect(await h.repository.watchShare().first, isNull);
  });
}
