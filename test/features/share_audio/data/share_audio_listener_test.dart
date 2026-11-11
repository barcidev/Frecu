// Oír el audio compartido (épica compartir el audio, corte C4): CUANDO
// alguien comparte ENTONCES quien escucha responde su oferta con Opus de
// música; CUANDO mueve el volumen o silencia ENTONCES cambia solo ese audio
// y no envía nada; CUANDO alguien habla ENTONCES baja al 25 %; CUANDO quien
// comparte se detiene o se va ENTONCES se quita su audio.
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/room/data/models/signaling_message.dart';
import 'package:frecu/features/room/domain/entities/participant.dart';
import 'package:frecu/features/room/domain/entities/talk_mode.dart';
import 'package:frecu/features/share_audio/data/models/share_audio_event.dart';

import 'share_audio_fakes.dart';

void main() {
  setUpAll(ShareAudioHarness.registerFallbacks);

  late ShareAudioHarness h;

  setUp(() => h = ShareAudioHarness());
  tearDown(() => h.dispose());

  /// peer_0 empieza a compartir y le ofrece a este teléfono (peer_1).
  Future<void> hearPeer0() async {
    h.incoming
      ..add(const SignalingMessage.shareAudio(peerId: 'peer_0', active: true))
      ..add(
        SignalingMessage.shareOffer(
          from: 'peer_0',
          to: 'peer_1',
          sdp: opusSdp('offer-0'),
        ),
      );
    await h.flush();
  }

  test(
    'AC7: responde la oferta de quien comparte con Opus de música',
    () async {
      await hearPeer0();

      final share = await h.repository.watchShare().first;
      expect(share?.sharerId, 'peer_0');
      expect(share?.mine, isFalse);
      // Con los STUN y TURN de la voz.
      expect(h.receiver.calls, contains('createAnswer peer_0 1'));
      final answer = h.sentOf<SignalingShareAnswerMessage>().single;
      expect(answer.to, 'peer_0');
      expect(answer.sdp, contains('stereo=1'));
      expect(answer.sdp, contains('sprop-stereo=1'));
      expect(answer.sdp, contains('maxaveragebitrate=96000'));
      expect(answer.sdp, contains('maxplaybackrate=48000'));
      expect(answer.sdp, contains('useinbandfec=1'));
      expect(h.receiver.localAnswers['peer_0'], answer.sdp);
      expect(h.sent.whereType<SignalingAnswerMessage>(), isEmpty);
      expect(h.capture.calls, isEmpty);
    },
  );

  test('AC7: los candidatos de quien comparte llegan al receptor y los propios '
      'salen como share_ice', () async {
    await hearPeer0();

    h.incoming.add(
      const SignalingMessage.shareIce(
        from: 'peer_0',
        to: 'peer_1',
        candidate: 'cand-0',
      ),
    );
    h.events.add(
      const ShareAudioEvent.ice(peerId: 'peer_0', candidate: 'cand-own'),
    );
    await h.flush();

    expect(h.receiver.calls, contains('addIce peer_0 cand-0'));
    final ice = h.sentOf<SignalingShareIceMessage>().single;
    expect(ice.to, 'peer_0');
    expect(ice.candidate, 'cand-own');
  });

  test('AC7: la oferta de quien no comparte (el anfitrión no lo dejó) se '
      'ignora', () async {
    await hearPeer0();
    h.sent.clear();

    h.incoming.add(
      SignalingMessage.shareOffer(
        from: 'peer_2',
        to: 'peer_1',
        sdp: opusSdp('offer-2'),
      ),
    );
    await h.flush();

    expect(h.receiver.calls, isNot(contains('createAnswer peer_2 1')));
    expect(h.sent, isEmpty);
    expect((await h.repository.watchShare().first)?.sharerId, 'peer_0');
  });

  test('AC11: el volumen y el silencio solo cambian ese audio', () async {
    await hearPeer0();
    h.sent.clear();
    expect(h.receiver.volumes.last, 1);

    await h.repository.setVolume(0.5);
    expect(h.receiver.volumes.last, 0.5);

    await h.repository.setMuted(muted: true);
    expect(h.receiver.volumes.last, 0);

    await h.repository.setMuted(muted: false);
    expect(h.receiver.volumes.last, 0.5);

    await h.flush();
    expect(h.sent, isEmpty);
    expect(h.capture.calls, isEmpty);
  });

  test(
    'AC12: mientras otra persona habla baja al 25 % y luego vuelve',
    () async {
      await hearPeer0();
      await h.repository.setVolume(0.8);

      h.voice.speakingPeers.add({'peer_2'});
      await h.flush();
      expect(h.receiver.volumes.last, closeTo(0.2, 1e-9));

      h.voice.speakingPeers.add(const {});
      await h.flush();
      expect(h.receiver.volumes.last, closeTo(0.8, 1e-9));
    },
  );

  test('AC12: la voz propia también lo baja, en PTT y en Abierto', () async {
    await hearPeer0();

    h.voice.mode.add(TalkMode.pushToTalk);
    h.voice.talking.add(true);
    await h.flush();
    expect(h.receiver.volumes.last, 0.25);

    h.voice.talking.add(false);
    await h.flush();
    expect(h.receiver.volumes.last, 1);

    // En Abierto cuenta la voz detectada, no el micrófono abierto.
    h.voice.mode.add(TalkMode.openMic);
    h.voice.talking.add(true);
    await h.flush();
    expect(h.receiver.volumes.last, 1);

    h.voice.voiceDetected.add(true);
    await h.flush();
    expect(h.receiver.volumes.last, 0.25);

    h.voice.voiceDetected.add(false);
    await h.flush();
    expect(h.receiver.volumes.last, 1);
  });

  test('AC12: el audio entra desde 0 hasta su volumen', () async {
    await h.dispose();
    h = ShareAudioHarness(fadeOver: const Duration(milliseconds: 100));

    await hearPeer0();
    expect(h.receiver.volumes.first, lessThan(0.2));

    await Future<void>.delayed(const Duration(milliseconds: 250));
    expect(h.receiver.volumes.last, 1);
    final volumes = h.receiver.volumes;
    for (var i = 1; i < volumes.length; i++) {
      expect(volumes[i], greaterThanOrEqualTo(volumes[i - 1]));
    }
  });

  test('AC14: con active: false de quien comparte se quita su audio', () async {
    await hearPeer0();

    h.incoming.add(
      const SignalingMessage.shareAudio(peerId: 'peer_0', active: false),
    );
    await h.flush();

    expect(h.receiver.calls, contains('closePeer peer_0'));
    expect(await h.repository.watchShare().first, isNull);
  });

  test('AC14: si quien comparte se va sin avisar se quita igual', () async {
    await hearPeer0();

    h.incoming.add(const SignalingMessage.peerLeft(peerId: 'peer_0'));
    await h.flush();

    expect(h.receiver.calls, contains('closePeer peer_0'));
    expect(await h.repository.watchShare().first, isNull);
  });

  test('AC14: al cerrarse la frecu se deja de oír', () async {
    await hearPeer0();

    h.incoming.add(const SignalingMessage.roomClosed(reason: 'host_left'));
    await h.flush();

    expect(h.receiver.calls, contains('closePeer peer_0'));
    expect(await h.repository.watchShare().first, isNull);
  });

  test('AC15: quien escucha y vuelve con su mismo id lo sigue oyendo; con otro '
      'id espera la oferta nueva', () async {
    await hearPeer0();
    const participants = [
      Participant(id: 'peer_0', displayName: 'Ana'),
      Participant(id: 'peer_1', displayName: 'Yo'),
    ];

    h.incoming.add(
      const SignalingMessage.welcome(
        peerId: 'peer_1',
        participants: participants,
      ),
    );
    await h.flush();
    expect((await h.repository.watchShare().first)?.sharerId, 'peer_0');
    expect(h.receiver.calls, isNot(contains('closePeer peer_0')));

    h.incoming.add(
      const SignalingMessage.welcome(
        peerId: 'peer_5',
        participants: participants,
      ),
    );
    await h.flush();
    expect(h.receiver.calls, contains('closePeer peer_0'));
    expect(await h.repository.watchShare().first, isNull);
  });
}
