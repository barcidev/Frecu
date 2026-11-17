// AC3: CUANDO se mantiene presionado el núcleo PTT y la transmisión falla ENTONCES el núcleo deja de verse al aire aunque el dedo siga apoyado y aparece el aviso de micrófono no disponible (`mic_notice`).
// AC4: CUANDO en micrófono abierto se toca el núcleo o se elige «Abierto» y la transmisión falla ENTONCES el núcleo sigue en silencio y aparece el aviso de micrófono no disponible.
// AC5: CUANDO, tras un fallo, la transmisión vuelve a salir bien ENTONCES el aviso se va y el núcleo presionado vuelve a verse al aire.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/app/app.dart';
import 'package:frecu/app/router/app_router.dart';
import 'package:frecu/app/router/app_router.gr.dart';
import 'package:frecu/core/error/failure.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/room/domain/entities/audio_route.dart';
import 'package:frecu/features/room/domain/entities/participant.dart';
import 'package:frecu/features/room/domain/entities/room_status.dart';
import 'package:frecu/features/room/domain/entities/talk_mode.dart';
import 'package:frecu/features/room/domain/repositories/room_repository.dart';
import 'package:frecu/features/room/domain/repositories/voice_repository.dart';
import 'package:frecu/features/room/presentation/providers/room_provider.dart';
import 'package:frecu/features/room/presentation/providers/voice_provider.dart';
import 'package:frecu/i18n/strings.g.dart';
import 'package:mocktail/mocktail.dart';

class _MockRoomRepository extends Mock implements RoomRepository {}

class _MockVoiceRepository extends Mock implements VoiceRepository {}

const _alice = Participant(id: 'peer-1', displayName: 'Alice', isHost: true);
const _bob = Participant(id: 'peer-2', displayName: 'Bob');

const Result<void> _ok = Result.success(null);
const Result<void> _failed = Result.failure(Failure.audio());

void main() {
  setUpAll(() {
    registerFallbackValue(TalkMode.pushToTalk);
    LocaleSettings.setLocaleSync(AppLocale.es);
  });

  late _MockRoomRepository room;
  late _MockVoiceRepository voice;
  late StreamController<RoomStatus> status;
  late StreamController<List<Participant>> participants;
  late StreamController<bool> talking;
  late StreamController<TalkMode> mode;
  late StreamController<AudioRoute> route;

  setUp(() {
    final dispatcher = TestWidgetsFlutterBinding.instance.platformDispatcher
      ..accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        disableAnimations: true,
      );
    addTearDown(dispatcher.clearAccessibilityFeaturesTestValue);
    room = _MockRoomRepository();
    voice = _MockVoiceRepository();
    status = StreamController<RoomStatus>.broadcast();
    participants = StreamController<List<Participant>>.broadcast();
    talking = StreamController<bool>.broadcast();
    mode = StreamController<TalkMode>.broadcast();
    route = StreamController<AudioRoute>.broadcast();

    when(() => room.watchStatus()).thenAnswer((_) => status.stream);
    when(() => room.watchParticipants()).thenAnswer((_) => participants.stream);
    when(() => voice.initializeAudio()).thenAnswer((_) async => _ok);
    when(() => voice.watchIsTalking()).thenAnswer((_) => talking.stream);
    when(() => voice.watchSpeakingPeers())
        .thenAnswer((_) => const Stream.empty());
    when(() => voice.watchTalkMode()).thenAnswer((_) => mode.stream);
    when(() => voice.watchAudioRoute()).thenAnswer((_) => route.stream);
    when(() => voice.watchAvailableAudioRoutes())
        .thenAnswer((_) => const Stream.empty());
    when(() => voice.startTalking()).thenAnswer((_) async => _failed);
    when(() => voice.stopTalking()).thenAnswer((_) async => _ok);
    when(() => voice.setTalkMode(any())).thenAnswer((_) async => _ok);
    when(() => voice.dispose()).thenAnswer((_) async {});
  });

  tearDown(() async {
    for (final controller in [status, participants, talking, mode, route]) {
      await controller.close();
    }
  });

  Future<void> enterRoom(WidgetTester tester) async {
    final router = AppRouter();
    await tester.pumpWidget(
      TranslationProvider(
        child: ProviderScope(
          overrides: [
            roomRepositoryProvider.overrideWithValue(room),
            voiceRepositoryProvider.overrideWithValue(voice),
          ],
          child: FrecuApp(appRouter: router),
        ),
      ),
    );
    await tester.pumpAndSettle();
    unawaited(router.push(RoomRoute(roomId: 'room-123')));
    await tester.pumpAndSettle();
    status.add(const RoomStatus.connected());
    participants.add(const [_alice, _bob]);
    await tester.pumpAndSettle();
  }

  String label(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const Key('ptt_core_label'))).data!;

  Finder notice() => find.byKey(const Key('mic_notice'));

  testWidgets('AC3: si PTT no puede transmitir, el núcleo no queda al aire '
      'con el dedo apoyado y aparece el aviso de micrófono', (tester) async {
    await enterRoom(tester);
    expect(notice(), findsNothing);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('ptt_button'))),
    );
    await tester.pump();
    await tester.pump();
    await tester.pump();

    verify(() => voice.startTalking()).called(1);
    expect(label(tester), 'MANTÉN');
    expect(notice(), findsOneWidget);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(label(tester), 'MANTÉN');
  });

  testWidgets('AC4: en Abierto, si tocar el núcleo no abre el micrófono, '
      'sigue en silencio y aparece el aviso', (tester) async {
    await enterRoom(tester);
    mode.add(TalkMode.openMic);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('mic_toggle_button')));
    await tester.pumpAndSettle();

    verify(() => voice.startTalking()).called(1);
    expect(label(tester), 'SILENCIO');
    expect(notice(), findsOneWidget);
  });

  testWidgets('AC4: si al elegir «Abierto» no se abre el micrófono, aparece '
      'el aviso', (tester) async {
    await enterRoom(tester);

    await tester.tap(find.byKey(const Key('mode_open_mic')));
    await tester.pumpAndSettle();

    verify(() => voice.setTalkMode(TalkMode.openMic)).called(1);
    verify(() => voice.startTalking()).called(1);
    expect(notice(), findsOneWidget);
  });

  testWidgets('AC5: cuando vuelve a transmitir bien, el aviso se va y el '
      'núcleo presionado se ve al aire', (tester) async {
    await enterRoom(tester);

    final first = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('ptt_button'))),
    );
    await tester.pump();
    await tester.pump();
    await first.up();
    await tester.pumpAndSettle();
    expect(notice(), findsOneWidget);

    when(() => voice.startTalking()).thenAnswer((_) async => _ok);
    final second = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('ptt_button'))),
      pointer: 2,
    );
    await tester.pump();
    await tester.pump();
    await tester.pump();

    expect(notice(), findsNothing);
    expect(label(tester), 'AL AIRE');

    await second.up();
    await tester.pumpAndSettle();
  });
}
