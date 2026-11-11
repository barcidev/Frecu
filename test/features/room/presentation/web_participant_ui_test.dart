// AC3: CUANDO un participante web está en la frecu ENTONCES bajo su nombre en la malla se lee «Navegador» con el ícono de globo en lugar de «Por internet»; las leyendas de enlace, silencio y habla siguen mandando sobre ella.
// AC4: CUANDO entra un participante web ENTONCES la app muestra el aviso «<nombre> entró desde el navegador» con el ícono de globo, en lugar de «<nombre> se unió».
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/app/app.dart';
import 'package:frecu/app/router/app_router.dart';
import 'package:frecu/app/router/app_router.gr.dart';
import 'package:frecu/core/constants/cloud_config.dart';
import 'package:frecu/core/design/icons/fr_icon.dart';
import 'package:frecu/core/design/icons/fr_icons.dart';
import 'package:frecu/core/design/widgets/fr_toast.dart';
import 'package:frecu/core/design/widgets/status_island.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/room/domain/entities/participant.dart';
import 'package:frecu/features/room/domain/entities/room.dart';
import 'package:frecu/features/room/domain/entities/room_status.dart';
import 'package:frecu/features/room/domain/entities/talk_mode.dart';
import 'package:frecu/features/room/domain/repositories/room_repository.dart';
import 'package:frecu/features/room/domain/repositories/voice_repository.dart';
import 'package:frecu/features/room/presentation/providers/room_provider.dart';
import 'package:frecu/features/room/presentation/providers/voice_provider.dart';
import 'package:frecu/features/room/presentation/widgets/room_mesh_scene.dart';
import 'package:frecu/i18n/strings.g.dart';
import 'package:mocktail/mocktail.dart';

class _MockRoomRepository extends Mock implements RoomRepository {}

class _MockVoiceRepository extends Mock implements VoiceRepository {}

class _TestRoomNotifier extends RoomNotifier {
  _TestRoomNotifier(this._room);

  final Room _room;

  @override
  Room? build() => _room;
}

const _cloud = CloudConfig('https://frecu.example.workers.dev');
const _ana = Participant(id: 'peer_1', displayName: 'Ana', isHost: true);
const _sofi = Participant(
  id: 'peer_2',
  displayName: 'Sofi',
  remote: true,
  web: true,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _MockRoomRepository rooms;
  late _MockVoiceRepository voice;
  late StreamController<List<Participant>> people;

  final room = Room(
    id: 'room-1',
    name: 'Ruta',
    hostAddress: '',
    port: 47800,
    accessCode: '7788',
    createdAt: DateTime(2026, 11, 11),
    internetId: '0123456789abcdef0123456789abcdef',
    hosting: true,
  );

  setUp(() {
    LocaleSettings.setLocaleSync(AppLocale.es);
    rooms = _MockRoomRepository();
    voice = _MockVoiceRepository();
    people = StreamController<List<Participant>>.broadcast();
    when(() => rooms.watchStatus())
        .thenAnswer((_) => Stream.value(const RoomStatus.connected()));
    when(() => rooms.localParticipantId).thenReturn('peer_1');
    when(() => rooms.watchParticipants()).thenAnswer((_) => people.stream);
    when(() => voice.initializeAudio())
        .thenAnswer((_) async => const Result.success(null));
    when(() => voice.watchIsTalking()).thenAnswer((_) => Stream.value(false));
    when(() => voice.watchSpeakingPeers()).thenAnswer((_) => Stream.value({}));
    when(() => voice.watchTalkMode())
        .thenAnswer((_) => Stream.value(TalkMode.pushToTalk));
    when(() => voice.setTalkMode(any()))
        .thenAnswer((_) async => const Result.success(null));
  });

  tearDown(() => people.close());

  setUpAll(() => registerFallbackValue(TalkMode.pushToTalk));

  Future<void> pumpRoom(
    WidgetTester tester,
    List<Participant> participants,
  ) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final router = AppRouter();
    await tester.pumpWidget(
      TranslationProvider(
        child: ProviderScope(
          overrides: [
            roomRepositoryProvider.overrideWithValue(rooms),
            voiceRepositoryProvider.overrideWithValue(voice),
            roomNotifierProvider.overrideWith(() => _TestRoomNotifier(room)),
            cloudConfigProvider.overrideWithValue(_cloud),
          ],
          child: FrecuApp(appRouter: router),
        ),
      ),
    );
    unawaited(router.push(RoomRoute(roomId: room.id)));
    await tester.pump();
    people.add(participants);
    await tester.pumpAndSettle();
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
  }

  testWidgets('AC3: a web participant reads «Navegador» with a globe under '
      'their name, not «Por internet»', (tester) async {
    await pumpRoom(tester, const [
      _ana,
      _sofi,
      Participant(id: 'peer_3', displayName: 'Beto', remote: true),
    ]);

    final label = find.byKey(const ValueKey('mesh_label_peer_2'));
    expect(
      find.descendant(
        of: label,
        matching: find.text(t.room.mesh.browser.toUpperCase()),
      ),
      findsOneWidget,
    );
    final icon = tester.widget<FrIcon>(
      find.descendant(of: label, matching: find.byType(FrIcon)),
    );
    expect(icon.icon, FrIcons.globe);
    // «Por internet» queda para la etiqueta de la frecu y para Beto.
    expect(find.text(t.room.mesh.internet.toUpperCase()), findsNWidgets(2));
    await leave(tester);
  });

  test('AC3: link, mute and speech captions still win over «Navegador»', () {
    const web = MeshNode(
      id: 'w',
      name: 'Sofi',
      slot: 1,
      remote: true,
      web: true,
    );

    expect(meshCaption(web), MeshCaption.browser);
    expect(
      meshCaption(
        const MeshNode(
          id: 'w',
          name: 'Sofi',
          slot: 1,
          remote: true,
          web: true,
          muted: true,
        ),
      ),
      MeshCaption.muted,
    );
    expect(
      meshCaption(
        const MeshNode(
          id: 'w',
          name: 'Sofi',
          slot: 1,
          remote: true,
          web: true,
          speaking: true,
        ),
      ),
      MeshCaption.speaking,
    );
    expect(
      meshCaption(
        const MeshNode(
          id: 'w',
          name: 'Sofi',
          slot: 1,
          remote: true,
          web: true,
          link: MeshLink.link,
        ),
      ),
      MeshCaption.connecting,
    );
    expect(
      meshCaption(const MeshNode(id: 'r', name: 'Beto', slot: 2, remote: true)),
      MeshCaption.internet,
    );
  });

  testWidgets('AC4: a web participant joining shows «entró desde el '
      'navegador» with a globe instead of «se unió»', (tester) async {
    const beto = Participant(id: 'peer_3', displayName: 'Beto', remote: true);
    await pumpRoom(tester, const [_ana, beto]);

    people.add(const [_ana, beto, _sofi]);
    await tester.pumpAndSettle();

    final message = t.room.mesh.browserJoined(name: 'Sofi');
    expect(find.text(message), findsOneWidget);
    final toast = tester.widget<FrToast>(find.byType(FrToast));
    expect(toast.message, message);
    expect(toast.drawnIcon, FrIcons.globe);
    final island = tester.widget<StatusIsland>(find.byType(StatusIsland));
    expect(island.label, isNot(t.room.talk.island.joined(name: 'Sofi')));
    await leave(tester);
  });
}
