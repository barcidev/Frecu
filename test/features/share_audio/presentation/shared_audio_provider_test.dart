// AC9: `SharedAudioClock` da el «mm:ss» desde que empezó el audio compartido.
// AC11: CUANDO quien escucha mueve el volumen o toca silenciar ENTONCES solo se llama a `setVolume` o `setMuted` del repositorio; silenciado, el volumen que se ve es 0.
// AC19: CUANDO se lee `sharedAudioProvider` en Android o iOS ENTONCES escucha al repositorio desde ya; CUANDO no es Android ni iOS ENTONCES no crea el repositorio.
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/core/error/failure.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/share_audio/domain/entities/audio_share.dart';
import 'package:frecu/features/share_audio/presentation/providers/share_audio_provider.dart';
import 'package:frecu/features/share_audio/presentation/providers/share_audio_repository_provider.dart';
import 'package:frecu/features/share_audio/presentation/widgets/shared_audio_clock.dart';

import 'share_audio_fake_repository.dart';

final _start = DateTime(2026, 11, 11, 20);

ProviderContainer _container(FakeShareAudioRepository repository) {
  final container = ProviderContainer(
    overrides: [
      shareAudioAvailableProvider.overrideWithValue(true),
      shareAudioRepositoryProvider.overrideWithValue(repository),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

/// Deja pasar los eventos de los flujos del repositorio.
Future<void> _flush() => Future<void>.delayed(Duration.zero);

void main() {
  group('AC19: el estado vive desde que se lee', () {
    test('AC19: sin Android ni iOS no crea el repositorio', () {
      var created = false;
      final container = ProviderContainer(
        overrides: [
          shareAudioAvailableProvider.overrideWithValue(false),
          shareAudioRepositoryProvider.overrideWith((ref) {
            created = true;
            return FakeShareAudioRepository();
          }),
        ],
      );
      addTearDown(container.dispose);

      final state = container.read(sharedAudioProvider);

      expect(created, isFalse);
      expect(state.supported, isFalse);
      expect(state.share, isNull);
    });

    test('AC19: refleja si puede compartir, quién comparte, nivel y '
        'personas', () async {
      final repository = FakeShareAudioRepository();
      // Leerlo basta para que escuche al repositorio (P221).
      final container = _container(repository)..read(sharedAudioProvider);
      await _flush();
      expect(container.read(sharedAudioProvider).supported, isTrue);

      repository.share.add(
        AudioShare(sharerId: 'me', mine: true, startedAt: _start),
      );
      repository.level.add(0.6);
      repository.listeners.add(4);
      await _flush();

      final state = container.read(sharedAudioProvider);
      expect(state.mine, isTrue);
      expect(state.theirs, isNull);
      expect(state.level, 0.6);
      expect(state.listeners, 4);

      final theirs = AudioShare(
        sharerId: 'ana',
        mine: false,
        startedAt: _start,
      );
      repository.share.add(theirs);
      await _flush();
      expect(container.read(sharedAudioProvider).theirs, theirs);
      expect(container.read(sharedAudioProvider).mine, isFalse);

      repository.share.add(null);
      await _flush();
      expect(container.read(sharedAudioProvider).share, isNull);
    });

    test('AC19: un teléfono que no admite compartir lo dice', () async {
      final container = _container(FakeShareAudioRepository(supported: false))
        ..read(sharedAudioProvider);
      await _flush();
      expect(container.read(sharedAudioProvider).supported, isFalse);
    });
  });

  group('AC19: empezar y detener', () {
    test('AC19: start devuelve el resultado según el fallo', () async {
      final repository = FakeShareAudioRepository();
      final container = _container(repository);
      final notifier = container.read(sharedAudioProvider.notifier);

      expect(await notifier.start(), ShareAudioOutcome.started);

      repository.startResult = const Result.failure(
        Failure.permissionDenied(permission: 'mediaProjection'),
      );
      expect(await notifier.start(), ShareAudioOutcome.cancelled);

      repository.startResult = const Result.failure(
        Failure.audio(message: 'busy'),
      );
      expect(await notifier.start(), ShareAudioOutcome.busy);

      repository.startResult = const Result.failure(Failure.network());
      expect(await notifier.start(), ShareAudioOutcome.failed);

      expect(repository.calls, ['start', 'start', 'start', 'start']);
    });

    test('AC19: mientras empieza queda en `starting`', () async {
      final repository = FakeShareAudioRepository()..startResult = null;
      final container = _container(repository);
      final notifier = container.read(sharedAudioProvider.notifier);

      final outcome = notifier.start();
      expect(container.read(sharedAudioProvider).starting, isTrue);
      repository.starting!.complete(const Result.success(null));
      expect(await outcome, ShareAudioOutcome.started);
      expect(container.read(sharedAudioProvider).starting, isFalse);
    });

    test('AC19: stop llama al repositorio', () async {
      final repository = FakeShareAudioRepository();
      final container = _container(repository);
      await container.read(sharedAudioProvider.notifier).stop();
      expect(repository.calls, ['stop']);
    });
  });

  group('AC11: volumen y silencio solo en este teléfono', () {
    test('AC11: el volumen llega al repositorio y se guarda', () async {
      final repository = FakeShareAudioRepository();
      final container = _container(repository);
      final notifier = container.read(sharedAudioProvider.notifier);

      await notifier.setVolume(0.4);

      expect(repository.calls, ['setVolume 0.4']);
      expect(container.read(sharedAudioProvider).volume, 0.4);
      expect(container.read(sharedAudioProvider).shownVolume, 0.4);
    });

    test('AC11: silenciado se ve en 0 y mover el volumen lo activa', () async {
      final repository = FakeShareAudioRepository();
      final container = _container(repository);
      final notifier = container.read(sharedAudioProvider.notifier);

      await notifier.toggleMuted();
      expect(container.read(sharedAudioProvider).muted, isTrue);
      expect(container.read(sharedAudioProvider).shownVolume, 0);

      await notifier.setVolume(0.7);
      expect(container.read(sharedAudioProvider).muted, isFalse);
      expect(container.read(sharedAudioProvider).shownVolume, 0.7);

      await notifier.toggleMuted();
      await notifier.toggleMuted();
      expect(repository.calls, [
        'setMuted true',
        'setMuted false',
        'setVolume 0.7',
        'setMuted true',
        'setMuted false',
      ]);
    });
  });

  group('AC9: reloj «mm:ss»', () {
    test('AC9: formatea minutos y segundos', () {
      expect(SharedAudioClock.format(Duration.zero), '00:00');
      expect(SharedAudioClock.format(const Duration(seconds: 72)), '01:12');
      expect(SharedAudioClock.format(const Duration(minutes: 75)), '75:00');
      expect(SharedAudioClock.format(const Duration(seconds: -3)), '00:00');
    });

    testWidgets('AC9: avanza cada segundo desde que empezó', (tester) async {
      var now = _start.add(const Duration(seconds: 71));
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SharedAudioClock(
            startedAt: _start,
            now: () => now,
            builder: (context, time) => Text(time),
          ),
        ),
      );
      expect(find.text('01:11'), findsOneWidget);

      now = now.add(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('01:12'), findsOneWidget);
    });
  });
}
