// AC5: CUANDO la app comparte o muestra el enlace de una frecu por internet que ya tiene alias ENTONCES usa `https://join.frecu.app/<alias>#<código>`. El texto compartido es «Únete a mi frecu «<nombre>» en Frecu: join.frecu.app/<alias>#<código>» (y su versión en inglés), y bajo «Compartir enlace» se lee `join.frecu.app/<alias>`. Para eso, el relé del anfitrión guarda el alias que manda el Worker en el estado de la frecu y le publica `room_info` con el nombre y la nota al conectar y al reconectar. Sin alias todavía, la app usa el enlace largo de hoy y no muestra enlace.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/app/app.dart';
import 'package:frecu/app/router/app_router.dart';
import 'package:frecu/app/router/app_router.gr.dart';
import 'package:frecu/core/constants/cloud_config.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/room/domain/entities/participant.dart';
import 'package:frecu/features/room/domain/entities/room.dart';
import 'package:frecu/features/room/domain/entities/room_reach.dart';
import 'package:frecu/features/room/domain/entities/room_status.dart';
import 'package:frecu/features/room/domain/entities/talk_mode.dart';
import 'package:frecu/features/room/domain/repositories/room_alias_source.dart';
import 'package:frecu/features/room/domain/repositories/room_repository.dart';
import 'package:frecu/features/room/domain/repositories/voice_repository.dart';
import 'package:frecu/features/room/presentation/providers/room_provider.dart';
import 'package:frecu/features/room/presentation/providers/share_provider.dart';
import 'package:frecu/features/room/presentation/providers/voice_provider.dart';
import 'package:frecu/i18n/strings.g.dart';
import 'package:mocktail/mocktail.dart';

class _MockRoomRepository extends Mock implements RoomRepository {}

class _MockAliasRepository extends Mock
    implements RoomRepository, RoomAliasSource {}

class _MockVoiceRepository extends Mock implements VoiceRepository {}

class _TestRoomNotifier extends RoomNotifier {
  _TestRoomNotifier(this._room);

  final Room _room;

  @override
  Room? build() => _room;
}

const _id = '0123456789abcdef0123456789abcdef';
const _cloud = CloudConfig('https://join.frecu.app');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final room = Room(
    id: 'room-1',
    name: 'Ruta',
    hostAddress: '',
    port: 47800,
    accessCode: '7788',
    createdAt: DateTime(2026, 11, 11),
    internetId: _id,
    hosting: true,
  );

  group('invite sheet', () {
    late _MockRoomRepository rooms;
    late _MockVoiceRepository voice;
    late List<String> shared;

    setUp(() {
      LocaleSettings.setLocaleSync(AppLocale.es);
      rooms = _MockRoomRepository();
      voice = _MockVoiceRepository();
      shared = [];
      when(() => rooms.watchStatus())
          .thenAnswer((_) => Stream.value(const RoomStatus.connected()));
      when(() => rooms.localParticipantId).thenReturn('peer_1');
      when(() => rooms.watchParticipants()).thenAnswer(
        (_) => Stream.value(const [
          Participant(id: 'peer_1', displayName: 'Ana', isHost: true),
          Participant(id: 'peer_2', displayName: 'Beto', remote: true),
        ]),
      );
      when(() => voice.initializeAudio())
          .thenAnswer((_) async => const Result.success(null));
      when(() => voice.watchIsTalking()).thenAnswer((_) => Stream.value(false));
      when(() => voice.watchSpeakingPeers())
          .thenAnswer((_) => Stream.value({}));
      when(() => voice.watchTalkMode())
          .thenAnswer((_) => Stream.value(TalkMode.pushToTalk));
      when(() => voice.setTalkMode(any()))
          .thenAnswer((_) async => const Result.success(null));
    });

    tearDown(() => LocaleSettings.setLocaleSync(AppLocale.es));

    setUpAll(() => registerFallbackValue(TalkMode.pushToTalk));

    /// Abre la frecu [active] y su hoja de invitar, y toca «Compartir
    /// enlace».
    Future<void> shareFrom(WidgetTester tester, Room active) async {
      tester.view
        ..physicalSize = const Size(1170, 2532)
        ..devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final router = AppRouter();
      await tester.pumpWidget(
        TranslationProvider(
          child: ProviderScope(
            overrides: [
              roomRepositoryProvider.overrideWithValue(rooms),
              voiceRepositoryProvider.overrideWithValue(voice),
              roomNotifierProvider.overrideWith(
                () => _TestRoomNotifier(active),
              ),
              cloudConfigProvider.overrideWithValue(_cloud),
              shareTextProvider.overrideWithValue((text) async {
                shared.add(text);
              }),
            ],
            child: FrecuApp(appRouter: router),
          ),
        ),
      );
      unawaited(router.push(RoomRoute(roomId: active.id)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('invite_button')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('invite_share_button')));
      await tester.tap(find.byKey(const Key('invite_share_button')));
      await tester.pump();
    }

    Future<void> leave(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 50));
    }

    testWidgets('AC5: with an alias, the sheet shares and shows the short '
        'link', (tester) async {
      await shareFrom(tester, room.copyWith(alias: '7KQ2X9'));

      expect(shared, [
        'Únete a mi frecu «Ruta» en Frecu: join.frecu.app/7KQ2X9#7788',
      ]);
      expect(
        tester.widget<Text>(find.byKey(const Key('invite_short_link'))).data,
        'join.frecu.app/7KQ2X9',
      );
      await leave(tester);
    });

    testWidgets('AC5: the short link is shared in English too', (tester) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.en));

      await shareFrom(tester, room.copyWith(alias: '7KQ2X9'));

      expect(shared, [
        'Join my frecu “Ruta” on Frecu: join.frecu.app/7KQ2X9#7788',
      ]);
      await leave(tester);
    });

    testWidgets('AC5: without an alias, the sheet shares the long link and '
        'shows none', (tester) async {
      await shareFrom(tester, room);

      expect(shared, hasLength(1));
      expect(shared.single, contains('https://join.frecu.app/j/$_id#c=7788'));
      expect(find.byKey(const Key('invite_short_link')), findsNothing);
      expect(find.textContaining('join.frecu.app'), findsNothing);
      await leave(tester);
    });
  });

  group('room state', () {
    late _MockAliasRepository repository;
    late StreamController<String?> aliases;
    late ProviderContainer container;

    void stubCreateRoom(Room created) {
      when(
        () => repository.createRoom(
          name: any(named: 'name'),
          accessCode: any(named: 'accessCode'),
          displayName: any(named: 'displayName'),
          note: any(named: 'note'),
          reach: any(named: 'reach'),
        ),
      ).thenAnswer((_) async => Result.success(created));
    }

    setUpAll(() => registerFallbackValue(RoomReach.local));

    setUp(() {
      repository = _MockAliasRepository();
      aliases = StreamController<String?>.broadcast();
      when(() => repository.watchAlias()).thenAnswer((_) => aliases.stream);
      container = ProviderContainer.test(
        overrides: [roomRepositoryProvider.overrideWithValue(repository)],
      );
    });

    tearDown(() => aliases.close());

    test(
      'AC5: the internet room keeps the alias the host relay gets',
      () async {
        stubCreateRoom(room.copyWith(hosting: false));
        final notifier = container.read(roomNotifierProvider.notifier);

        await notifier.createRoom(
          name: 'Ruta',
          accessCode: '7788',
          reach: RoomReach.internet,
        );
        expect(container.read(roomNotifierProvider)?.alias, isNull);

        aliases.add('7KQ2X9');
        await pumpEventQueue();
        expect(container.read(roomNotifierProvider)?.alias, '7KQ2X9');

        aliases.add(null);
        await pumpEventQueue();
        expect(container.read(roomNotifierProvider)?.alias, isNull);
      },
    );

    test('AC5: a local room ignores aliases', () async {
      stubCreateRoom(room.copyWith(internetId: null, hosting: false));
      final notifier = container.read(roomNotifierProvider.notifier);

      await notifier.createRoom(name: 'Ruta', accessCode: '7788');
      aliases.add('7KQ2X9');
      await pumpEventQueue();

      expect(container.read(roomNotifierProvider)?.alias, isNull);
    });
  });
}
