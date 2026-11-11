// AC2: CUANDO el teléfono admite compartir audio ENTONCES la cabecera lleva un cuarto botón «Compartir audio» (`FrIcons.cast`) antes de Mensajes, Invitar y Salir, los cuatro de 40 px, que abre la hoja; encendido si este teléfono comparte y apagado (`muted`) si comparte otra persona. CUANDO no lo admite ENTONCES lleva solo los tres de siempre.
// AC9: CUANDO este teléfono comparte ENTONCES la franja propia aparece entre la malla y los controles, la isla dice «Compartes audio · mm:ss» y la malla «Tú · compartes audio».
// AC10: CUANDO otra persona empieza a compartir ENTONCES aparece el aviso «<Nombre> empezó a compartir audio», la isla «<Nombre> comparte audio», «Comparte audio» en la malla y la franja ajena «Audio de <Nombre>», que baja mientras alguien habla.
// AC13: CUANDO hay una franja ENTONCES el núcleo PTT se dibuja al 76 % y la pantalla cabe en 360 × 640 dp; sin franja vuelve a su tamaño.
// AC17: CUANDO la app está en inglés ENTONCES el botón, el aviso, la isla y la malla salen en inglés.
// AC19: CUANDO se entra a la frecu ENTONCES la pantalla lee `sharedAudioProvider` y escucha el audio compartido desde ya.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/app/app.dart';
import 'package:frecu/app/router/app_router.dart';
import 'package:frecu/app/router/app_router.gr.dart';
import 'package:frecu/core/design/icons/fr_icon.dart';
import 'package:frecu/core/design/icons/fr_icons.dart';
import 'package:frecu/core/design/widgets/fr_icon_button.dart';
import 'package:frecu/core/design/widgets/status_island.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/room/domain/entities/audio_route.dart';
import 'package:frecu/features/room/domain/entities/participant.dart';
import 'package:frecu/features/room/domain/entities/room.dart';
import 'package:frecu/features/room/domain/entities/room_status.dart';
import 'package:frecu/features/room/domain/entities/talk_mode.dart';
import 'package:frecu/features/room/domain/repositories/room_repository.dart';
import 'package:frecu/features/room/domain/repositories/voice_repository.dart';
import 'package:frecu/features/room/presentation/providers/room_provider.dart';
import 'package:frecu/features/room/presentation/providers/voice_provider.dart';
import 'package:frecu/features/room/presentation/widgets/mic_control_section.dart';
import 'package:frecu/features/room/presentation/widgets/ptt_core.dart';
import 'package:frecu/features/room/presentation/widgets/room_header.dart';
import 'package:frecu/features/room/presentation/widgets/room_mesh.dart';
import 'package:frecu/features/share_audio/domain/entities/audio_share.dart';
import 'package:frecu/features/share_audio/presentation/providers/share_audio_provider.dart';
import 'package:frecu/features/share_audio/presentation/providers/share_audio_repository_provider.dart';
import 'package:frecu/features/share_audio/presentation/widgets/share_audio_sheet.dart';
import 'package:frecu/features/share_audio/presentation/widgets/shared_audio_strip.dart';
import 'package:frecu/i18n/strings.g.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../../share_audio/presentation/share_audio_fake_repository.dart';

class _MockRooms extends Mock implements RoomRepository {}

class _MockVoiceRepository extends Mock implements VoiceRepository {}

class _ActiveRoom extends RoomNotifier {
  _ActiveRoom(this._room);

  final Room _room;

  @override
  Room? build() => _room;
}

const _ok = Result<void>.success(null);
const _andres = Participant(id: 'peer_1', displayName: 'Andrés', isHost: true);
const _ana = Participant(id: 'peer_2', displayName: 'Ana');
const _leo = Participant(id: 'peer_3', displayName: 'Leo');

Room _room() => Room(
  id: 'room-123',
  name: 'Ruta 40',
  hostAddress: '192.168.1.20',
  port: 47800,
  accessCode: '4821',
  createdAt: DateTime.now().subtract(const Duration(minutes: 3)),
  hosting: true,
);

final _header = find.byType(RoomHeader);

List<FrIconButton> _headerButtons(WidgetTester tester) => tester
    .widgetList<FrIconButton>(
      find.descendant(of: _header, matching: find.byType(FrIconButton)),
    )
    .toList();

FrIconButton _shareButton(WidgetTester tester) =>
    tester.widget<FrIconButton>(find.byKey(const Key('share_audio_button')));

void main() {
  setUpAll(() => registerFallbackValue(TalkMode.pushToTalk));

  late _MockRooms rooms;
  late _MockVoiceRepository voice;
  late FakeShareAudioRepository shareAudio;
  late StreamController<RoomStatus> status;
  late StreamController<List<Participant>> participants;
  late StreamController<Set<String>> speaking;

  setUp(() {
    LocaleSettings.setLocaleSync(AppLocale.es);
    // El núcleo, la malla y las franjas animan sin fin: con movimiento
    // reducido quedan quietos y pumpAndSettle termina.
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

    when(() => rooms.watchStatus()).thenAnswer((_) => status.stream);
    when(() => rooms.watchParticipants())
        .thenAnswer((_) => participants.stream);
    when(() => rooms.localParticipantId).thenReturn('peer_1');
    when(() => rooms.leaveRoom()).thenAnswer((_) async => _ok);
    when(() => voice.initializeAudio()).thenAnswer((_) async => _ok);
    when(() => voice.watchIsTalking()).thenAnswer((_) => const Stream.empty());
    when(() => voice.watchSpeakingPeers()).thenAnswer((_) => speaking.stream);
    when(() => voice.watchTalkMode()).thenAnswer((_) => const Stream.empty());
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

  /// Entra a la frecu de Andrés (este teléfono) con Ana y Leo.
  Future<void> enterRoom(WidgetTester tester) async {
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
    participants.add(const [_andres, _ana, _leo]);
    await tester.pumpAndSettle();
  }

  /// [sharerId] empieza a compartir; `peer_1` es este teléfono.
  Future<void> share(WidgetTester tester, String sharerId) async {
    shareAudio.share.add(
      AudioShare(
        sharerId: sharerId,
        mine: sharerId == 'peer_1',
        startedAt: DateTime.now().subtract(const Duration(seconds: 72)),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  /// Nadie comparte.
  Future<void> stopSharing(WidgetTester tester) async {
    shareAudio.share.add(null);
    await tester.pump();
    await tester.pump();
  }

  /// Deja pasar el aviso (2,6 s) y lo demás pendiente.
  Future<void> settle(WidgetTester tester) =>
      tester.pumpAndSettle(const Duration(seconds: 3));

  group('AC2: cuarto botón de la cabecera', () {
    testWidgets('AC2: sin poder compartir, la cabecera lleva solo Mensajes, '
        'Invitar y Salir', (tester) async {
      shareAudio.supported = false;
      await enterRoom(tester);

      expect(_headerButtons(tester).map((button) => button.drawnIcon), [
        FrIcons.msg,
        FrIcons.qr,
        FrIcons.exit,
      ]);
      expect(find.byKey(const Key('share_audio_button')), findsNothing);
    });

    testWidgets('AC2: con Android 10 o más, «Compartir audio» va primero, '
        'los cuatro de 40 px, y abre la hoja', (tester) async {
      await enterRoom(tester);

      final buttons = _headerButtons(tester);
      expect(buttons.map((button) => button.drawnIcon), [
        FrIcons.cast,
        FrIcons.msg,
        FrIcons.qr,
        FrIcons.exit,
      ]);
      expect(buttons.every((button) => button.compact), isTrue);
      final share = _shareButton(tester);
      expect(share.semanticLabel, 'Compartir audio');
      expect(share.selected, isFalse);
      expect(share.variant, FrIconButtonVariant.filled);

      await tester.tap(find.byKey(const Key('share_audio_button')));
      await tester.pumpAndSettle();
      expect(find.byType(ShareAudioSheet), findsOneWidget);
    });

    testWidgets('AC2: encendido mientras este teléfono comparte y apagado, '
        'pero activo, si comparte otra persona', (tester) async {
      await enterRoom(tester);

      await share(tester, 'peer_1');
      expect(_shareButton(tester).selected, isTrue);

      await stopSharing(tester);
      await share(tester, 'peer_2');
      final busy = _shareButton(tester);
      expect(busy.selected, isFalse);
      expect(busy.variant, FrIconButtonVariant.muted);
      expect(busy.onPressed, isNotNull);

      await tester.tap(find.byKey(const Key('share_audio_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('share_audio_busy')), findsOneWidget);
      await settle(tester);
    });
  });

  group('AC9 y AC10: franja y aviso', () {
    testWidgets('AC9: si este teléfono comparte, la franja propia va entre '
        'la malla y los controles, sin aviso', (tester) async {
      await enterRoom(tester);
      expect(find.byType(OwnSharedAudioStrip), findsNothing);

      await share(tester, 'peer_1');

      final strip = tester.getRect(find.byType(OwnSharedAudioStrip));
      final mesh = tester.getRect(find.byType(RoomMesh));
      final controls = tester.getRect(find.byType(MicControlSection));
      expect(strip.top, greaterThanOrEqualTo(tester.getRect(_header).bottom));
      expect(strip.top, greaterThan(mesh.center.dy));
      expect(strip.bottom, lessThanOrEqualTo(controls.top));
      expect(
        find.textContaining('empezó a compartir audio', findRichText: true),
        findsNothing,
      );
    });

    testWidgets('AC10: si Ana empieza a compartir, aparece el aviso «Ana '
        'empezó a compartir audio» y la franja «Audio de Ana»', (tester) async {
      await enterRoom(tester);

      await share(tester, 'peer_2');

      expect(
        find.text('Ana empezó a compartir audio', findRichText: true),
        findsOneWidget,
      );
      expect(find.byType(PeerSharedAudioStrip), findsOneWidget);
      expect(find.text('Audio de Ana'), findsOneWidget);
      expect(
        tester
            .widget<PeerSharedAudioStrip>(find.byType(PeerSharedAudioStrip))
            .name,
        'Ana',
      );
      await settle(tester);
      expect(
        find.text('Ana empezó a compartir audio', findRichText: true),
        findsNothing,
      );
    });

    testWidgets('AC10: la franja baja mientras alguien habla y vuelve al '
        'terminar', (tester) async {
      await enterRoom(tester);
      await share(tester, 'peer_2');
      await settle(tester);

      SharedAudioStrip strip() =>
          tester.widget<SharedAudioStrip>(find.byType(SharedAudioStrip));
      expect(strip().ducked, isFalse);

      speaking.add({'peer_3'});
      await tester.pump();
      await tester.pump();
      expect(strip().ducked, isTrue);

      speaking.add(const {});
      await tester.pump();
      await tester.pump();
      expect(strip().ducked, isFalse);
    });
  });

  group('AC9 y AC10: malla', () {
    Finder label(String id) => find.byKey(ValueKey('mesh_label_$id'));

    testWidgets('AC9: si este teléfono comparte, la malla dice «Tú · '
        'compartes audio» bajo su nombre', (tester) async {
      await enterRoom(tester);
      expect(find.text('TÚ · COMPARTES AUDIO'), findsNothing);

      await share(tester, 'peer_1');

      expect(
        find.descendant(
          of: label('peer_1'),
          matching: find.text('TÚ · COMPARTES AUDIO'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: label('peer_1'), matching: find.byType(FrIcon)),
        findsOneWidget,
      );
    });

    testWidgets('AC10: si Ana comparte, la malla dice «Comparte audio» '
        'solo bajo su nombre', (tester) async {
      await enterRoom(tester);

      await share(tester, 'peer_2');

      expect(
        find.descendant(
          of: label('peer_2'),
          matching: find.text('COMPARTE AUDIO'),
        ),
        findsOneWidget,
      );
      expect(find.text('COMPARTE AUDIO'), findsOneWidget);
      await settle(tester);
    });

    testWidgets('AC10: mientras Ana habla, su leyenda dice que habla y '
        'vuelve a «Comparte audio» al terminar', (tester) async {
      await enterRoom(tester);
      await share(tester, 'peer_2');
      await settle(tester);

      speaking.add({'peer_2'});
      await tester.pump();
      await tester.pump();
      expect(find.text('COMPARTE AUDIO'), findsNothing);

      speaking.add(const {});
      await tester.pump();
      await tester.pump();
      expect(find.text('COMPARTE AUDIO'), findsOneWidget);
    });

    testWidgets('AC17: en inglés la malla dice «Sharing audio»', (
      tester,
    ) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.en));
      addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.es));
      await enterRoom(tester);

      await share(tester, 'peer_2');

      expect(find.text('SHARING AUDIO'), findsOneWidget);
      await settle(tester);
    });
  });

  group('AC9 y AC10: isla', () {
    String island(WidgetTester tester) =>
        tester.widget<StatusIsland>(find.byType(StatusIsland)).label;

    testWidgets('AC9: si este teléfono comparte, la isla dice «Compartes '
        'audio · mm:ss»', (tester) async {
      await enterRoom(tester);
      expect(island(tester), isNot(startsWith('Compartes audio')));

      await share(tester, 'peer_1');

      expect(island(tester), matches(RegExp(r'^Compartes audio · 01:1[23]$')));
    });

    testWidgets('AC10: si Ana comparte, la isla dice «Ana comparte audio» y, '
        'mientras habla, que habla', (tester) async {
      await enterRoom(tester);

      await share(tester, 'peer_2');
      await settle(tester);
      expect(island(tester), 'Ana comparte audio');

      speaking.add({'peer_2'});
      await tester.pump();
      await tester.pump();
      expect(island(tester), t.room.talk.island.receiving(name: 'Ana'));

      speaking.add(const {});
      await tester.pump();
      await tester.pump();
      expect(island(tester), 'Ana comparte audio');
    });

    testWidgets('AC17: en inglés la isla dice «Ana is sharing audio»', (
      tester,
    ) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.en));
      addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.es));
      await enterRoom(tester);

      await share(tester, 'peer_2');
      await settle(tester);

      expect(island(tester), 'Ana is sharing audio');
    });
  });

  group('AC13: botón de hablar compacto', () {
    testWidgets('AC13: con la franja el núcleo PTT se dibuja al 76 %, todo '
        'cabe en 360 × 640 y sin franja vuelve a su tamaño', (tester) async {
      tester.view
        ..physicalSize = const Size(360, 640)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await enterRoom(tester);
      final full = tester.getRect(find.byType(PttCore)).height;

      await share(tester, 'peer_1');
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(
        tester.getRect(find.byType(PttCore)).height,
        moreOrLessEquals(full * 0.76, epsilon: 1),
      );
      final screen = tester.getRect(find.byType(MaterialApp));
      expect(
        tester.getRect(find.byType(MicControlSection)).bottom,
        lessThanOrEqualTo(screen.bottom),
      );

      await stopSharing(tester);
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byType(PttCore)).height,
        moreOrLessEquals(full, epsilon: 1),
      );
    });
  });

  group('AC17 y AC19', () {
    testWidgets('AC17: en inglés el botón y el aviso salen en inglés', (
      tester,
    ) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.en));
      addTearDown(() => LocaleSettings.setLocaleSync(AppLocale.es));
      await enterRoom(tester);

      expect(_shareButton(tester).semanticLabel, 'Share audio');
      await share(tester, 'peer_2');
      expect(
        find.text('Ana started sharing audio', findRichText: true),
        findsOneWidget,
      );
      await settle(tester);
    });

    testWidgets('AC19: al entrar a la frecu ya se escucha el audio '
        'compartido', (tester) async {
      await enterRoom(tester);

      expect(shareAudio.share.hasListener, isTrue);
      expect(shareAudio.level.hasListener, isTrue);
      expect(shareAudio.listeners.hasListener, isTrue);
    });
  });
}
