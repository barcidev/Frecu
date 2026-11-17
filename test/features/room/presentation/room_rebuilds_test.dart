// AC4: CUANDO cambian los niveles o la calidad sin cambiar lo que muestra la sala ENTONCES la `RoomPage` y la malla no se reconstruyen (prueba que cuenta los `build`), y lo que se ve es igual que antes.
// AC5: CUANDO la sala queda tapada por otra ruta, en un `TickerMode` apagado o con la app en segundo plano ENTONCES los `FrLoop` detienen su `Ticker` y lo reanudan al volver, sin saltos en la animación; las pinturas con `MaskFilter.blur` estáticas quedan detrás de un `RepaintBoundary` que no se repinta con cada tic.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/app/app.dart';
import 'package:frecu/app/router/app_router.dart';
import 'package:frecu/app/router/app_router.gr.dart';
import 'package:frecu/core/design/widgets/signal_signature.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/room/domain/entities/audio_route.dart';
import 'package:frecu/features/room/domain/entities/link_quality.dart';
import 'package:frecu/features/room/domain/entities/participant.dart';
import 'package:frecu/features/room/domain/entities/room_status.dart';
import 'package:frecu/features/room/domain/entities/talk_mode.dart';
import 'package:frecu/features/room/domain/repositories/room_repository.dart';
import 'package:frecu/features/room/domain/repositories/voice_repository.dart';
import 'package:frecu/features/room/presentation/pages/room_page.dart';
import 'package:frecu/features/room/presentation/providers/room_provider.dart';
import 'package:frecu/features/room/presentation/providers/voice_provider.dart';
import 'package:frecu/features/room/presentation/widgets/ptt_core_face.dart';
import 'package:frecu/features/room/presentation/widgets/room_mesh.dart';
import 'package:frecu/i18n/strings.g.dart';
import 'package:mocktail/mocktail.dart';

class _MockRoomRepository extends Mock implements RoomRepository {}

class _MockVoiceRepository extends Mock implements VoiceRepository {}

const _jorge = Participant(id: 'p-1', displayName: 'Jorge', isHost: true);
const _ana = Participant(id: 'p-2', displayName: 'Ana');
const _leo = Participant(id: 'p-3', displayName: 'Leo');

/// Cuántas veces se reconstruyen la pantalla de la frecu y la malla.
class _Builds {
  int page = 0;
  int mesh = 0;

  void reset() => page = mesh = 0;
}

/// Cuenta los `build` de [RoomPage] y [RoomMesh] mientras dura la prueba.
_Builds _countBuilds() {
  final builds = _Builds();
  debugOnRebuildDirtyWidget = (element, _) {
    if (element.widget is RoomPage) builds.page++;
    if (element.widget is RoomMesh) builds.mesh++;
  };
  addTearDown(() => debugOnRebuildDirtyWidget = null);
  return builds;
}

/// Unos cuadros de animación (la malla y el núcleo no se asientan nunca).
Future<void> _frames(WidgetTester tester, [int count = 20]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// Nivel que muestra la firma de [name] en la malla.
double _level(WidgetTester tester, String name) =>
    tester
        .widget<SignalSignature>(
          find.descendant(
            of: find.byType(RoomMesh),
            matching: find.byWidgetPredicate(
              (w) => w is SignalSignature && w.name == name,
            ),
          ),
        )
        .levelOf
        ?.call(0) ??
    0;

/// Veces que se pinta la cara del núcleo (con sus sombras difuminadas)
/// durante [count] cuadros.
Future<int> _facePaints(WidgetTester tester, int count) async {
  final face = tester.renderObject(find.byType(PttCoreFace));
  var paints = 0;
  debugOnProfilePaint = (object) {
    if (identical(object, face)) paints++;
  };
  try {
    await _frames(tester, count);
  } finally {
    debugOnProfilePaint = null;
  }
  return paints;
}

void main() {
  setUpAll(() {
    registerFallbackValue(TalkMode.pushToTalk);
    LocaleSettings.setLocaleSync(AppLocale.es);
  });

  late _MockRoomRepository room;
  late _MockVoiceRepository voice;
  late StreamController<List<Participant>> participants;
  late StreamController<Set<String>> speaking;
  late StreamController<double> local;
  late StreamController<Map<String, double>> peers;
  late StreamController<Map<String, LinkQuality>> quality;

  setUp(() {
    room = _MockRoomRepository();
    voice = _MockVoiceRepository();
    participants = StreamController<List<Participant>>.broadcast();
    speaking = StreamController<Set<String>>.broadcast();
    local = StreamController<double>.broadcast();
    peers = StreamController<Map<String, double>>.broadcast();
    quality = StreamController<Map<String, LinkQuality>>.broadcast();
    const ok = Result<void>.success(null);
    when(room.watchStatus)
        .thenAnswer((_) => Stream.value(const RoomStatus.connected()));
    when(room.watchParticipants).thenAnswer((_) => participants.stream);
    when(() => room.localParticipantId).thenReturn('p-1');
    when(voice.initializeAudio).thenAnswer((_) async => ok);
    when(voice.watchIsTalking).thenAnswer((_) => const Stream.empty());
    when(voice.watchSpeakingPeers).thenAnswer((_) => speaking.stream);
    when(voice.watchTalkMode).thenAnswer((_) => const Stream.empty());
    when(voice.watchAudioRoute)
        .thenAnswer((_) => Stream.value(AudioRoute.speaker));
    when(voice.watchAvailableAudioRoutes)
        .thenAnswer((_) => const Stream.empty());
    when(voice.watchLocalLevel).thenAnswer((_) => local.stream);
    when(voice.watchPeerLevels).thenAnswer((_) => peers.stream);
    when(voice.watchPeerQuality).thenAnswer((_) => quality.stream);
    when(() => voice.setTalkMode(any())).thenAnswer((_) async => ok);
    when(voice.dispose).thenAnswer((_) async {});
  });

  tearDown(() async {
    for (final controller in [participants, speaking, local, peers, quality]) {
      await controller.close();
    }
  });

  /// Entra a la frecu con Jorge, Ana y Leo, con la animación encendida.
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
    await _frames(tester, 60);
    unawaited(router.push(RoomRoute(roomId: 'room-123')));
    await _frames(tester, 60);
    participants.add(const [_jorge, _ana, _leo]);
    speaking.add(const {'p-2'});
    await _frames(tester, 60);
  }

  testWidgets('AC4: con los niveles de voz no se reconstruyen la pantalla ni '
      'la malla, y la malla los muestra', (tester) async {
    await enterRoom(tester);
    final builds = _countBuilds();

    for (var i = 1; i <= 10; i++) {
      local.add(i / 10);
      peers.add({'p-2': i / 20, 'p-3': 0.3});
      await _frames(tester, 3);
    }
    await _frames(tester, 60);

    expect(builds.page, 0);
    expect(builds.mesh, 0);
    final levels = tester.widget<RoomMesh>(find.byType(RoomMesh)).levels;
    expect(levels.keys, unorderedEquals(['p-1', 'p-2', 'p-3']));
    expect(levels['p-1'], 1);
    expect(_level(tester, 'Ana'), closeTo(levels['p-2']!, 0.01));
    expect(_level(tester, 'Leo'), 0);
  });

  testWidgets('AC4: una calidad de enlace igual no reconstruye la pantalla '
      'ni la malla; una distinta sí', (tester) async {
    await enterRoom(tester);
    quality.add({'p-2': LinkQuality.weak});
    await _frames(tester);
    final builds = _countBuilds();

    for (var i = 0; i < 5; i++) {
      quality.add({'p-2': LinkQuality.weak});
      await _frames(tester, 5);
    }
    expect(builds.page, 0);
    expect(builds.mesh, 0);

    quality.add(const {});
    await _frames(tester);
    expect(builds.page, greaterThan(0));
  });

  testWidgets('AC5: las sombras difuminadas de la cara del núcleo no se '
      'repintan con cada cuadro', (tester) async {
    await enterRoom(tester);
    expect(await _facePaints(tester, 60), 0);
  });
}
