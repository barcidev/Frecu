// AC1: CUANDO el anfitrión de una frecu por internet toca Salir y hay otras personas con la app ENTONCES ve «¿Qué pasa con la frecu?» con «Que siga sin mí» (marcada) y «Cerrarla para todos»; al seguir con la primera ve «¿Quién lleva la frecu?» solo con quienes tienen la app (sin los invitados web ni él mismo), con quien lleva más tiempo sugerida; «Pasar a «nombre» y salir» pasa la frecu a esa persona y vuelve al inicio sin la pantalla de cierre.
// AC2: CUANDO el anfitrión de una frecu por internet toca Salir y solo quedan invitados web ENTONCES ve la hoja «Cerrar la frecu para todos» de siempre, sin «¿Qué pasa con la frecu?».
// AC3: CUANDO en una frecu por internet con el botón «Compartir audio», micrófono abierto y gente hablando el anfitrión toca «Salir de la frecu» en la cabecera ENTONCES se abre la misma hoja que con el botón Atrás («¿Qué pasa con la frecu?»).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/app/app.dart';
import 'package:frecu/app/router/app_router.dart';
import 'package:frecu/app/router/app_router.gr.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/lobby/presentation/widgets/room_reach_step.dart';
import 'package:frecu/features/room/domain/entities/audio_route.dart';
import 'package:frecu/features/room/domain/entities/participant.dart';
import 'package:frecu/features/room/domain/entities/room.dart';
import 'package:frecu/features/room/domain/entities/room_reach.dart';
import 'package:frecu/features/room/domain/entities/room_status.dart';
import 'package:frecu/features/room/domain/entities/room_succession.dart';
import 'package:frecu/features/room/domain/entities/talk_mode.dart';
import 'package:frecu/features/room/domain/repositories/room_handover.dart';
import 'package:frecu/features/room/domain/repositories/room_repository.dart';
import 'package:frecu/features/room/domain/repositories/voice_repository.dart';
import 'package:frecu/features/room/presentation/pages/room_page.dart';
import 'package:frecu/features/room/presentation/providers/room_provider.dart';
import 'package:frecu/features/room/presentation/providers/voice_provider.dart';
import 'package:frecu/features/room/presentation/widgets/leave_sheet.dart';
import 'package:frecu/features/room/presentation/widgets/room_closed_view.dart';
import 'package:frecu/features/room/presentation/widgets/room_handover.dart';
import 'package:frecu/features/share_audio/presentation/providers/share_audio_provider.dart';
import 'package:frecu/features/share_audio/presentation/providers/share_audio_repository_provider.dart';
import 'package:frecu/i18n/strings.g.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../../share_audio/presentation/share_audio_fake_repository.dart';

/// Repositorio de la frecu que también pasa la frecu.
class _MockRooms extends Mock implements RoomRepository, RoomHandover {}

class _MockVoiceRepository extends Mock implements VoiceRepository {}

class _ActiveRoom extends RoomNotifier {
  _ActiveRoom(this._room);

  final Room _room;

  @override
  Room? build() => _room;
}

const _ok = Result<void>.success(null);
const _andres = Participant(id: 'peer_1', displayName: 'Andrés', isHost: true);
const _ana = Participant(id: 'peer_2', displayName: 'Ana', remote: true);
const _leo = Participant(id: 'peer_3', displayName: 'Leo', remote: true);
const _rosa = Participant(
  id: 'web_1',
  displayName: 'Rosa',
  remote: true,
  web: true,
);
const _tomas = Participant(
  id: 'web_2',
  displayName: 'Tomás',
  remote: true,
  web: true,
);

/// Frecu por internet que abrió este teléfono.
Room _room() => Room(
  id: 'room-123',
  name: 'Ruta 40',
  hostAddress: '192.168.1.20',
  port: 47800,
  accessCode: '4821',
  createdAt: DateTime.now().subtract(const Duration(minutes: 3)),
  internetId: 'k7m2p9',
  hosting: true,
);

RoomMember _member(Participant person, int minute) => RoomMember(
  id: person.id,
  displayName: person.displayName,
  joinedAt: DateTime(2026, 11, 11, 16, minute),
);

/// Sucesión por internet con [members]: quien entra desde el navegador
/// nunca está en ella.
RoomSuccession _succession(List<RoomMember> members) => RoomSuccession(
  term: 1,
  handover: true,
  name: 'Ruta 40',
  accessCode: '4821',
  reach: RoomReach.internet,
  internetId: 'k7m2p9',
  hostSecret: 'secret',
  members: members,
);

void main() {
  setUpAll(() => registerFallbackValue(TalkMode.pushToTalk));

  late _MockRooms rooms;
  late _MockVoiceRepository voice;
  late FakeShareAudioRepository shareAudio;
  late StreamController<RoomStatus> status;
  late StreamController<List<Participant>> participants;
  late StreamController<Set<String>> speaking;
  late RoomSuccession succession;

  setUp(() {
    LocaleSettings.setLocaleSync(AppLocale.es);
    // El núcleo PTT y la malla animan sin fin: con movimiento reducido
    // quedan quietos y pumpAndSettle termina.
    final dispatcher = TestWidgetsFlutterBinding.instance.platformDispatcher
      ..accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        disableAnimations: true,
      );
    addTearDown(dispatcher.clearAccessibilityFeaturesTestValue);
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    rooms = _MockRooms();
    voice = _MockVoiceRepository();
    shareAudio = FakeShareAudioRepository();
    status = StreamController<RoomStatus>.broadcast();
    participants = StreamController<List<Participant>>.broadcast();
    speaking = StreamController<Set<String>>.broadcast();
    succession = _succession([
      _member(_andres, 20),
      _member(_ana, 31),
      _member(_leo, 40),
    ]);

    when(() => rooms.watchStatus()).thenAnswer((_) => status.stream);
    when(() => rooms.watchParticipants())
        .thenAnswer((_) => participants.stream);
    when(() => rooms.localParticipantId).thenReturn('peer_1');
    when(() => rooms.leaveRoom()).thenAnswer((_) async => _ok);
    when(() => rooms.succession).thenAnswer((_) => succession);
    when(() => rooms.watchSuccession())
        .thenAnswer((_) => Stream.value(succession));
    when(() => rooms.watchHostChanges())
        .thenAnswer((_) => const Stream.empty());
    when(() => rooms.handOver(any())).thenAnswer((_) async => _ok);
    when(() => voice.initializeAudio()).thenAnswer((_) async => _ok);
    when(() => voice.watchIsTalking()).thenAnswer((_) => const Stream.empty());
    when(() => voice.watchSpeakingPeers()).thenAnswer((_) => speaking.stream);
    when(() => voice.watchTalkMode())
        .thenAnswer((_) => Stream.value(TalkMode.openMic));
    when(() => voice.watchAudioRoute())
        .thenAnswer((_) => const Stream<AudioRoute>.empty());
    when(() => voice.watchAvailableAudioRoutes())
        .thenAnswer((_) => const Stream.empty());
    when(() => voice.setTalkMode(any())).thenAnswer((_) async => _ok);
    when(() => voice.leaveMesh()).thenAnswer((_) async {});
    when(() => voice.dispose()).thenAnswer((_) async {});
  });

  tearDown(() async {
    await status.close();
    await participants.close();
    await speaking.close();
  });

  /// Entra como anfitrión (Andrés) a la frecu por internet con [people].
  Future<void> enterRoom(
    WidgetTester tester, {
    List<Participant> people = const [_andres, _ana, _leo, _rosa, _tomas],
  }) async {
    final router = AppRouter();
    await tester.pumpWidget(
      TranslationProvider(
        child: ProviderScope(
          overrides: [
            roomRepositoryProvider.overrideWithValue(rooms),
            voiceRepositoryProvider.overrideWithValue(voice),
            roomNotifierProvider.overrideWith(() => _ActiveRoom(_room())),
            shareAudioAvailableProvider.overrideWithValue(true),
            shareAudioRepositoryProvider.overrideWithValue(shareAudio),
          ],
          child: FrecuApp(appRouter: router),
        ),
      ),
    );
    await tester.pumpAndSettle();
    unawaited(router.push(RoomRoute(roomId: 'room-123')));
    await tester.pumpAndSettle();
    status.add(const RoomStatus.connected());
    participants.add(people);
    // Deja pasar los avisos de quienes entraron desde el navegador.
    await tester.pumpAndSettle(const Duration(seconds: 3));
  }

  Future<void> tapLeave(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('leave_button')));
    await tester.pumpAndSettle();
  }

  group('AC1: traspaso al salir de una frecu por internet', () {
    testWidgets('AC1: el anfitrión ve «¿Qué pasa con la frecu?» con «Que '
        'siga sin mí» marcada y «Cerrarla para todos»', (tester) async {
      await enterRoom(tester);

      await tapLeave(tester);

      expect(find.byType(HandoverChoiceSheet), findsOneWidget);
      expect(find.byType(LeaveSheet), findsNothing);
      expect(find.text('¿Qué pasa con la frecu?'), findsOneWidget);
      expect(
        find.text('Llevas la frecu y hay 4 personas más.'),
        findsOneWidget,
      );
      final keep = tester.widget<RoomReachOption>(
        find.byKey(const Key('handover_keep')),
      );
      final close = tester.widget<RoomReachOption>(
        find.byKey(const Key('handover_close')),
      );
      expect(keep.title, 'Que siga sin mí');
      expect(keep.selected, isTrue);
      expect(close.title, 'Cerrarla para todos');
      expect(close.selected, isFalse);
    });

    testWidgets('AC1: «¿Quién lleva la frecu?» solo lista a quienes tienen '
        'la app, y pasa la frecu y vuelve al inicio', (tester) async {
      await enterRoom(tester);
      await tapLeave(tester);

      await tester.tap(find.byKey(const Key('handover_next')));
      await tester.pumpAndSettle();

      expect(find.byType(HandoverPickSheet), findsOneWidget);
      expect(find.text('¿Quién lleva la frecu?'), findsOneWidget);
      expect(find.byKey(const Key('handover_peer_peer_2')), findsOneWidget);
      expect(find.byKey(const Key('handover_peer_peer_3')), findsOneWidget);
      expect(find.byKey(const Key('handover_peer_peer_1')), findsNothing);
      expect(find.byKey(const Key('handover_peer_web_1')), findsNothing);
      expect(find.byKey(const Key('handover_peer_web_2')), findsNothing);
      expect(find.text('LLEVA MÁS TIEMPO · SUGERIDA'), findsOneWidget);
      expect(find.text('Pasar a Ana y salir'), findsOneWidget);

      await tester.tap(find.byKey(const Key('handover_pass')));
      await tester.pumpAndSettle();

      verify(() => rooms.handOver('peer_2')).called(1);
      verifyNever(() => rooms.leaveRoom());
      expect(find.byType(RoomPage), findsNothing);
      expect(find.byType(RoomClosedView), findsNothing);
    });
  });

  group('AC2: solo quedan invitados web', () {
    testWidgets('AC2: el anfitrión ve la hoja de cerrar de siempre', (
      tester,
    ) async {
      succession = _succession([_member(_andres, 20)]);
      await enterRoom(tester, people: const [_andres, _rosa, _tomas]);

      await tapLeave(tester);

      expect(find.byType(LeaveSheet), findsOneWidget);
      expect(find.byType(HandoverChoiceSheet), findsNothing);
      expect(find.text('Cerrar la frecu para todos'), findsOneWidget);
    });
  });

  group('AC3: el botón de la cabecera, como Atrás', () {
    testWidgets('AC3: con «Compartir audio», micrófono abierto y gente '
        'hablando, «Salir» de la cabecera abre «¿Qué pasa con la frecu?»', (
      tester,
    ) async {
      await enterRoom(tester);
      expect(find.byKey(const Key('share_audio_button')), findsOneWidget);

      // Quién habla cambia entre que el dedo baja y sube.
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('leave_button'))),
      );
      speaking.add({'peer_2'});
      await tester.pump(const Duration(milliseconds: 40));
      speaking.add({'peer_2', 'web_1'});
      await tester.pump(const Duration(milliseconds: 40));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(find.byType(HandoverChoiceSheet), findsOneWidget);
      expect(find.byType(LeaveSheet), findsNothing);
    });

    testWidgets('AC3: Atrás abre la misma hoja', (tester) async {
      await enterRoom(tester);
      speaking.add({'peer_3'});
      await tester.pump();

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.byType(HandoverChoiceSheet), findsOneWidget);
      expect(find.byType(LeaveSheet), findsNothing);
    });
  });
}
