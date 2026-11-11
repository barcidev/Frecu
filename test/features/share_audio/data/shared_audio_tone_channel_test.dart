// Envío de la curva tipo Bose (épica ecualizar el audio compartido, corte
// C1): CUANDO la fuente de recepción envía `setTone` ENTONCES el canal recibe
// las dos curvas con su contrato; CUANDO quien escucha empieza a oír o cambia
// su volumen elegido ENTONCES se envían; CUANDO alguien habla, se silencia o
// entra la entrada suave ENTONCES no.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/room/data/models/signaling_message.dart';
import 'package:frecu/features/room/domain/entities/participant.dart';
import 'package:frecu/features/room/domain/entities/talk_mode.dart';
import 'package:frecu/features/share_audio/data/datasources/share_audio_channel.dart';
import 'package:frecu/features/share_audio/data/datasources/shared_audio_receiver_datasource.dart';
import 'package:frecu/features/share_audio/data/models/share_audio_event.dart';
import 'package:frecu/features/share_audio/data/repositories/share_audio_repository_impl.dart';
import 'package:frecu/features/share_audio/domain/entities/shared_audio_tone.dart';
import 'package:frecu/features/share_audio/domain/usecases/shared_audio_tone.dart';
import 'package:mocktail/mocktail.dart';

import 'share_audio_fakes.dart';

/// Receptor falso que además guarda cada curva enviada y el orden de las
/// llamadas de volumen y de curva.
class ToneReceiver extends FakeReceiver {
  final List<(SharedAudioTone, SharedAudioTone)> tones = [];
  final List<String> output = [];

  @override
  Future<void> setVolume(double volume) async {
    output.add('setVolume');
    await super.setVolume(volume);
  }

  @override
  Future<void> setTone({
    required SharedAudioTone builtIn,
    required SharedAudioTone headphones,
  }) async {
    output.add('setTone');
    tones.add((builtIn, headphones));
  }
}

/// Las dos curvas para el [volume] elegido.
(SharedAudioTone, SharedAudioTone) curvesFor(double volume) => (
  sharedAudioTone(volume, output: SharedAudioOutput.builtIn),
  sharedAudioTone(volume, output: SharedAudioOutput.headphones),
);

void main() {
  group('SharedAudioReceiverDataSource.setTone', () {
    late List<List<Object?>> calls;
    late SharedAudioReceiverDataSource receiver;

    setUp(() {
      calls = [];
      receiver = SharedAudioReceiverDataSource(
        ShareAudioChannel(
          invoke: (method, arguments) async {
            calls.add([method, arguments]);
            return null;
          },
          events: const Stream<Object?>.empty(),
        ),
      );
    });

    test('AC4: envía las dos curvas con preGainDb y bands de '
        '{filter, hz, q, db}', () async {
      await receiver.setTone(
        builtIn: sharedAudioTone(1, output: SharedAudioOutput.builtIn),
        headphones: sharedAudioTone(1, output: SharedAudioOutput.headphones),
      );

      expect(calls, [
        [
          'setTone',
          {
            'builtIn': {
              'preGainDb': -6.0,
              'bands': [
                {'filter': 'highPass', 'hz': 120.0, 'q': 0.707, 'db': 0.0},
                {'filter': 'lowShelf', 'hz': 180.0, 'q': 0.7, 'db': 3.0},
                {'filter': 'peaking', 'hz': 300.0, 'q': 1.0, 'db': -2.0},
                {'filter': 'peaking', 'hz': 2500.0, 'q': 1.4, 'db': -1.5},
                {'filter': 'highShelf', 'hz': 10000.0, 'q': 0.7, 'db': 2.0},
              ],
            },
            'headphones': {
              'preGainDb': -6.0,
              'bands': [
                {'filter': 'highPass', 'hz': 20.0, 'q': 0.707, 'db': 0.0},
                {'filter': 'lowShelf', 'hz': 90.0, 'q': 0.7, 'db': 5.0},
                {'filter': 'peaking', 'hz': 300.0, 'q': 1.0, 'db': -2.0},
                {'filter': 'peaking', 'hz': 2500.0, 'q': 1.4, 'db': -1.5},
                {'filter': 'highShelf', 'hz': 10000.0, 'q': 0.7, 'db': 2.0},
              ],
            },
          },
        ],
      ]);
    });

    test('AC4: cada tipo de filtro va con su nombre del contrato', () async {
      await receiver.setTone(
        builtIn: const SharedAudioTone(
          preGainDb: 0,
          bands: [
            ToneBand(filter: ToneFilter.highPass, hz: 1, q: 1, db: 0),
            ToneBand(filter: ToneFilter.lowShelf, hz: 2, q: 1, db: 1),
            ToneBand(filter: ToneFilter.peaking, hz: 3, q: 1, db: 2),
            ToneBand(filter: ToneFilter.highShelf, hz: 4, q: 1, db: 3),
          ],
        ),
        headphones: const SharedAudioTone(preGainDb: -1, bands: []),
      );

      final arguments = calls.single[1]! as Map<String, Object?>;
      final builtIn = arguments['builtIn']! as Map<String, Object?>;
      final bands = builtIn['bands']! as List<Object?>;
      expect(
        [for (final b in bands) (b! as Map<String, Object?>)['filter']],
        ['highPass', 'lowShelf', 'peaking', 'highShelf'],
      );
      expect(arguments['headphones'], {
        'preGainDb': -1.0,
        'bands': <Object?>[],
      });
    });
  });

  group('ShareAudioRepositoryImpl envía la curva', () {
    setUpAll(ShareAudioHarness.registerFallbacks);

    late MockSignaling signaling;
    late StreamController<SignalingMessage> incoming;
    late StreamController<ShareAudioEvent> events;
    late FakeRooms rooms;
    late FakeVoice voice;
    late ToneReceiver receiver;
    late ShareAudioRepositoryImpl repository;

    void build({Duration fadeOver = Duration.zero}) {
      repository = ShareAudioRepositoryImpl(
        capture: FakeCapture(),
        receiver: receiver,
        events: events.stream,
        signaling: signaling,
        rooms: rooms,
        voice: voice,
        iceServers: () => const [],
        fadeOver: fadeOver,
        fadeStep: const Duration(milliseconds: 5),
      );
    }

    setUp(() {
      signaling = MockSignaling();
      incoming = StreamController<SignalingMessage>.broadcast();
      events = StreamController<ShareAudioEvent>.broadcast();
      rooms = FakeRooms('peer_1', [
        for (final id in ['peer_0', 'peer_1', 'peer_2'])
          Participant(id: id, displayName: id),
      ]);
      voice = FakeVoice();
      receiver = ToneReceiver();
      when(() => signaling.messages).thenAnswer((_) => incoming.stream);
      when(() => signaling.isConnected).thenReturn(true);
      when(() => signaling.send(any())).thenAnswer((_) {});
    });

    tearDown(() async {
      await repository.dispose();
      await incoming.close();
      await events.close();
      await rooms.status.close();
      await voice.speakingPeers.close();
      await voice.talking.close();
      await voice.mode.close();
      await voice.voiceDetected.close();
    });

    Future<void> flush() async {
      for (var i = 0; i < 5; i++) {
        await Future<void>.delayed(Duration.zero);
      }
    }

    /// peer_0 empieza a compartir y le ofrece a este teléfono (peer_1).
    Future<void> hearPeer0() async {
      incoming
        ..add(const SignalingMessage.shareAudio(peerId: 'peer_0', active: true))
        ..add(
          SignalingMessage.shareOffer(
            from: 'peer_0',
            to: 'peer_1',
            sdp: opusSdp('offer-0'),
          ),
        );
      await flush();
    }

    test('AC3: al empezar a oír envía las dos curvas de su volumen', () async {
      build();
      await hearPeer0();

      expect(receiver.tones, [curvesFor(1)]);
      expect(receiver.output, contains('setTone'));
    });

    test('AC3: sin oír a nadie no envía curvas; al oír usa el volumen '
        'elegido antes', () async {
      build();
      await repository.setVolume(0.3);
      await flush();
      expect(receiver.tones, isEmpty);

      await hearPeer0();
      expect(receiver.tones, [curvesFor(0.3)]);
    });

    test('AC3: al cambiar el volumen elegido reenvía las curvas, y con el '
        'mismo no', () async {
      build();
      await hearPeer0();

      await repository.setVolume(0.65);
      await flush();
      await repository.setVolume(0.65);
      await flush();
      await repository.setVolume(1.4);
      await flush();

      expect(receiver.tones, [curvesFor(1), curvesFor(0.65), curvesFor(1)]);
    });

    test('AC3: al hablar alguien o silenciar solo cambia setVolume', () async {
      build();
      await hearPeer0();
      await repository.setVolume(0.5);
      await flush();
      final sent = receiver.tones.length;
      final volumes = receiver.volumes.length;

      voice.speakingPeers.add({'peer_2'});
      await flush();
      voice.speakingPeers.add(const {});
      voice.mode.add(TalkMode.pushToTalk);
      voice.talking.add(true);
      await flush();
      voice.talking.add(false);
      voice.voiceDetected.add(true);
      await flush();
      voice.voiceDetected.add(false);
      await repository.setMuted(muted: true);
      await flush();
      await repository.setMuted(muted: false);
      await flush();

      expect(receiver.tones, hasLength(sent));
      expect(receiver.tones.last, curvesFor(0.5));
      expect(receiver.volumes.length, greaterThan(volumes));
    });

    test('AC3: la entrada suave sube el volumen sin reenviar curvas', () async {
      build(fadeOver: const Duration(milliseconds: 30));
      await hearPeer0();
      await Future<void>.delayed(const Duration(milliseconds: 80));
      await flush();

      expect(receiver.volumes.length, greaterThan(2));
      expect(receiver.volumes.last, 1);
      expect(receiver.tones, [curvesFor(1)]);
    });

    test(
      'AC3: con un enlace nuevo de quien comparte vuelve a enviarlas',
      () async {
        build();
        await hearPeer0();
        incoming.add(
          const SignalingMessage.shareAudio(peerId: 'peer_0', active: false),
        );
        await flush();
        await hearPeer0();

        expect(receiver.tones, [curvesFor(1), curvesFor(1)]);
      },
    );
  });
}
