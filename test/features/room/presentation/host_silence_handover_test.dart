// AC1: CUANDO el anfitrión de una frecu con traspaso deja de responder ENTONCES la isla, en tono de aviso, dice ««anfitrión» no responde · N s» con los segundos que lleva sin responder, por encima de los eventos pasajeros.
//
// Durante un traspaso voluntario el anfitrión no deja de responder: ni el
// provider ni la pantalla de la frecu muestran la espera.

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/app/app.dart';
import 'package:frecu/app/router/app_router.dart';
import 'package:frecu/app/router/app_router.gr.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/room/data/datasources/proximity_datasource.dart';
import 'package:frecu/features/room/data/datasources/signaling_client_datasource.dart';
import 'package:frecu/features/room/data/datasources/signaling_server_datasource.dart';
import 'package:frecu/features/room/data/repositories/room_repository_impl.dart';
import 'package:frecu/features/room/domain/entities/audio_route.dart';
import 'package:frecu/features/room/domain/entities/room.dart';
import 'package:frecu/features/room/domain/entities/talk_mode.dart';
import 'package:frecu/features/room/domain/repositories/voice_repository.dart';
import 'package:frecu/features/room/presentation/pages/room_proximity.dart';
import 'package:frecu/features/room/presentation/providers/host_silence_provider.dart';
import 'package:frecu/features/room/presentation/providers/room_provider.dart';
import 'package:frecu/features/room/presentation/providers/voice_provider.dart';
import 'package:frecu/features/room/presentation/widgets/host_silence.dart';
import 'package:frecu/i18n/strings.g.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class _MockVoiceRepository extends Mock implements VoiceRepository {}

_MockVoiceRepository _mockVoice() {
  registerFallbackValue(TalkMode.pushToTalk);
  final voice = _MockVoiceRepository();
  const ok = Result<void>.success(null);
  when(voice.initializeAudio).thenAnswer((_) async => ok);
  when(voice.watchIsTalking).thenAnswer((_) => const Stream.empty());
  when(voice.watchSpeakingPeers).thenAnswer((_) => const Stream.empty());
  when(voice.watchTalkMode).thenAnswer((_) => const Stream.empty());
  when(voice.watchAudioRoute)
      .thenAnswer((_) => const Stream<AudioRoute>.empty());
  when(voice.watchAvailableAudioRoutes).thenAnswer((_) => const Stream.empty());
  when(() => voice.setTalkMode(any())).thenAnswer((_) async => ok);
  when(voice.leaveMesh).thenAnswer((_) async {});
  when(voice.dispose).thenAnswer((_) async {});
  return voice;
}

class _ActiveRoom extends RoomNotifier {
  _ActiveRoom(this._room);

  final Room _room;

  @override
  Room? build() => _room;
}

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.es));

  group('Traspaso voluntario sin espera de anfitrión', () {
    Future<(RoomRepositoryImpl, RoomRepositoryImpl, RoomRepositoryImpl)>
    openSharedRoom() async {
      final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final port = socket.port;
      await socket.close();
      RoomRepositoryImpl phone() => RoomRepositoryImpl(
        serverDataSource: SignalingServerDataSource(),
        clientDataSource: SignalingClientDataSource(),
        networkInterfacesProvider: () async => [_WifiInterface()],
        signalingPort: port,
      );
      final (andres, ana, leo) = (phone(), phone(), phone());
      await andres.createRoom(
        name: 'Ruta 40',
        accessCode: '4821',
        displayName: 'Andrés',
      );
      for (final (p, name) in [(ana, 'Ana'), (leo, 'Leo')]) {
        await p.joinRoom(
          hostAddress: '127.0.0.1',
          port: port,
          accessCode: '4821',
          displayName: name,
        );
      }
      for (final p in [andres, ana, leo]) {
        await p.watchSuccession().firstWhere((s) => s?.members.length == 3);
      }
      return (andres, ana, leo);
    }

    Future<void> disposeAll(List<RoomRepositoryImpl> phones) async {
      for (final p in phones) {
        await p.dispose();
      }
    }

    test(
      'AC1: hostSilenceProvider no emite espera durante un traspaso voluntario',
      () async {
        final (andres, ana, leo) = await openSharedRoom();
        addTearDown(() => disposeAll([leo, ana, andres]));
        final container = ProviderContainer(
          overrides: [roomRepositoryProvider.overrideWithValue(leo)],
        );
        addTearDown(container.dispose);
        final silences = <HostSilence?>[];
        final sub = container.listen(
          hostSilenceProvider,
          (_, next) => silences.add(next),
        );
        addTearDown(sub.close);

        final change = leo.watchHostChanges().first;
        await andres.handOver(ana.localParticipantId!);
        await change;
        await Future<void>.delayed(const Duration(milliseconds: 20));

        expect(silences.whereType<HostSilence>(), isEmpty);
        expect(container.read(hostSilenceProvider), isNull);
      },
    );

    testWidgets(
      'AC1: RoomPage no muestra «anfitrión no responde» durante el traspaso voluntario antes de «… lleva ahora la frecu»',
      (tester) async {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        SharedPreferencesAsyncPlatform.instance =
            InMemorySharedPreferencesAsync.empty();

        final (andres, ana, leo) = (await tester.runAsync(openSharedRoom))!;
        final router = AppRouter();
        final room = Room(
          id: 'room-123',
          name: 'Ruta 40',
          hostAddress: '127.0.0.1',
          port: 47800,
          accessCode: '4821',
          createdAt: DateTime.now(),
        );
        final container = ProviderContainer(
          overrides: [
            roomRepositoryProvider.overrideWithValue(leo),
            voiceRepositoryProvider.overrideWithValue(_mockVoice()),
            proximityProvider.overrideWithValue(
              ProximityDataSource(
                invoke: (_, _) async => true,
                events: const Stream.empty(),
              ),
            ),
            roomNotifierProvider.overrideWith(() => _ActiveRoom(room)),
          ],
        );
        final silences = <HostSilence?>[];
        final sub = container.listen(
          hostSilenceProvider,
          (_, next) => silences.add(next),
        );

        await tester.pumpWidget(
          TranslationProvider(
            child: UncontrolledProviderScope(
              container: container,
              child: FrecuApp(appRouter: router),
            ),
          ),
        );
        await tester.pumpAndSettle();
        unawaited(router.push(RoomRoute(roomId: 'room-123')));
        await tester.pumpAndSettle();
        expect(find.text('ANFITRIÓN · ANDRÉS'), findsOneWidget);

        var done = false;
        unawaited(leo.watchHostChanges().first.then((_) => done = true));
        await tester.runAsync(() => andres.handOver(ana.localParticipantId!));
        for (var i = 0; i < 150 && !done; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump();
          expect(find.textContaining('no responde'), findsNothing);
        }
        expect(done, isTrue);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(silences.whereType<HostSilence>(), isEmpty);
        expect(container.read(hostSilenceProvider), isNull);
        expect(find.textContaining('no responde'), findsNothing);
        expect(
          find.text(
            'Andrés salió · Ana lleva ahora la frecu',
            findRichText: true,
          ),
          findsOneWidget,
        );
        expect(find.text('ANFITRIÓN · ANA'), findsOneWidget);

        await tester.pumpAndSettle(const Duration(seconds: 3));
        sub.close();
        await tester.pumpWidget(const SizedBox());
        container.dispose();
        await tester.runAsync(() => disposeAll([leo, ana, andres]));
      },
    );
  });
}

class _WifiInterface extends Fake implements NetworkInterface {
  @override
  String get name => 'wlan0';
  @override
  final List<InterfaceAddress> addresses = [_WifiAddress()];
}

class _WifiAddress extends Fake implements InterfaceAddress {
  @override
  String get address => '192.168.1.20';
  @override
  bool get isLoopback => false;
}
