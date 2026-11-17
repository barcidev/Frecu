// AC3: CUANDO dos `VoiceState` tienen los mismos valores ENTONCES son iguales (`==` y `hashCode`, comparando conjuntos y mapas por contenido) y asignar uno igual no notifica a quienes lo vigilan.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/room/domain/entities/audio_route.dart';
import 'package:frecu/features/room/domain/entities/link_quality.dart';
import 'package:frecu/features/room/domain/entities/participant.dart';
import 'package:frecu/features/room/domain/entities/talk_mode.dart';
import 'package:frecu/features/room/domain/repositories/voice_repository.dart';
import 'package:frecu/features/room/presentation/providers/voice_provider.dart';
import 'package:mocktail/mocktail.dart';

class _MockVoiceRepository extends Mock implements VoiceRepository {}

/// Un estado con conjuntos y mapas nuevos en cada llamada, como los que
/// llegan de los streams de la voz.
VoiceState _state() => VoiceState(
  isTalking: true,
  talkMode: TalkMode.openMic,
  audioRoute: AudioRoute.bluetooth,
  availableAudioRoutes: Set.of(const {
    AudioRoute.speaker,
    AudioRoute.bluetooth,
  }),
  speakingPeers: Set.of(const {'p-2', 'p-3'}),
  mutedPeers: Set.of(const {'p-4'}),
  peerLinks: Map.of(const {'p-2': PeerConnectionState.connected}),
  peerQuality: Map.of(const {'p-2': LinkQuality.weak, 'p-3': LinkQuality.good}),
  bluetoothName: 'Auriculares',
);

void main() {
  group('Igualdad de VoiceState', () {
    test('AC3: dos estados con los mismos valores son iguales aunque sus '
        'conjuntos y mapas sean otros objetos', () {
      final a = _state();
      final b = _state();

      expect(identical(a.speakingPeers, b.speakingPeers), isFalse);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(const VoiceState(), const VoiceState());
    });

    test('AC3: el orden de conjuntos y mapas no importa', () {
      final a = _state().copyWith(
        speakingPeers: {'p-2', 'p-3'},
        peerQuality: {'p-2': LinkQuality.weak, 'p-3': LinkQuality.good},
      );
      final b = _state().copyWith(
        speakingPeers: {'p-3', 'p-2'},
        peerQuality: {'p-3': LinkQuality.good, 'p-2': LinkQuality.weak},
      );

      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });

    test('AC3: cualquier campo distinto los hace distintos', () {
      final base = _state();
      final others = [
        base.copyWith(isTalking: false),
        base.copyWith(voiceDetected: true),
        base.copyWith(talkMode: TalkMode.pushToTalk),
        base.copyWith(audioRoute: AudioRoute.speaker),
        base.copyWith(availableAudioRoutes: {AudioRoute.speaker}),
        base.copyWith(speakingPeers: {'p-2'}),
        base.copyWith(isInitialized: true),
        base.copyWith(mutedPeers: const {}),
        base.copyWith(peerLinks: {'p-2': PeerConnectionState.reconnecting}),
        base.copyWith(peerQuality: {'p-2': LinkQuality.good}),
        base.copyWith(clearBluetoothName: true),
      ];

      for (final other in others) {
        expect(other, isNot(base));
      }
    });
  });

  group('VoiceNotifier', () {
    late _MockVoiceRepository voice;
    late StreamController<Set<String>> speaking;
    late StreamController<Map<String, LinkQuality>> quality;

    setUp(() {
      voice = _MockVoiceRepository();
      speaking = StreamController<Set<String>>.broadcast();
      quality = StreamController<Map<String, LinkQuality>>.broadcast();
      when(voice.watchIsTalking).thenAnswer((_) => const Stream.empty());
      when(voice.watchSpeakingPeers).thenAnswer((_) => speaking.stream);
      when(voice.watchTalkMode).thenAnswer((_) => const Stream.empty());
      when(voice.watchAudioRoute).thenAnswer((_) => const Stream.empty());
      when(voice.watchAvailableAudioRoutes)
          .thenAnswer((_) => const Stream.empty());
      when(voice.watchPeerQuality).thenAnswer((_) => quality.stream);
      when(voice.dispose).thenAnswer((_) async {});
    });

    tearDown(() async {
      await speaking.close();
      await quality.close();
    });

    test(
      'AC3: asignar un estado igual no notifica a quienes lo vigilan',
      () async {
        final container = ProviderContainer(
          overrides: [voiceRepositoryProvider.overrideWithValue(voice)],
        );
        addTearDown(container.dispose);
        final seen = <VoiceState>[];
        container.listen(voiceNotifierProvider, (_, next) => seen.add(next));

        speaking.add({'p-2'});
        await pumpEventQueue();
        expect(seen, hasLength(1));

        speaking.add({'p-2'});
        quality.add(const {});
        await pumpEventQueue();
        expect(seen, hasLength(1));

        quality.add({'p-2': LinkQuality.weak});
        await pumpEventQueue();
        quality.add({'p-2': LinkQuality.weak});
        await pumpEventQueue();
        expect(seen, hasLength(2));
        expect(seen.last.peerQuality, {'p-2': LinkQuality.weak});
      },
    );
  });
}
