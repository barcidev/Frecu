// AC1: CUANDO cambian el nivel, las personas que oyen, el volumen o el silencio con la hoja «Compartir audio» abierta ENTONCES la hoja no se reconstruye (prueba que cuenta los `build`); CUANDO cambia quién comparte o empieza a pedirse el permiso ENTONCES se reconstruye y lo muestra como hoy.
// AC2: CUANDO este teléfono comparte y cambia solo el nivel ENTONCES ni `SharedAudioStrip` ni la franja propia se reconstruyen y solo el medidor se repinta con el nivel nuevo; el volumen y el silencio tampoco la reconstruyen; CUANDO cambian las personas que oyen ENTONCES la franja propia lo muestra. CUANDO otra persona comparte ENTONCES la franja ajena no se reconstruye con el nivel ni las personas, y sí con el volumen y el silencio.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/app/theme/app_theme.dart';
import 'package:frecu/core/design/widgets/fr_button.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/share_audio/domain/entities/audio_share.dart';
import 'package:frecu/features/share_audio/presentation/providers/share_audio_provider.dart';
import 'package:frecu/features/share_audio/presentation/providers/share_audio_repository_provider.dart';
import 'package:frecu/features/share_audio/presentation/widgets/share_audio_sheet.dart';
import 'package:frecu/features/share_audio/presentation/widgets/shared_audio_strip.dart';
import 'package:frecu/i18n/strings.g.dart';

import 'share_audio_fake_repository.dart';

final _start = DateTime(2026, 11, 11, 20);

/// Cuántas veces se reconstruyen la hoja y las franjas.
class _Builds {
  int sheet = 0;
  int strip = 0;
  int own = 0;
  int peer = 0;
}

/// Cuenta los `build` de la hoja y las franjas mientras dura la prueba.
_Builds _countBuilds() {
  final builds = _Builds();
  debugOnRebuildDirtyWidget = (element, _) {
    final widget = element.widget;
    if (widget is ShareAudioSheet) builds.sheet++;
    if (widget is SharedAudioStrip) builds.strip++;
    if (widget is OwnSharedAudioStrip) builds.own++;
    if (widget is PeerSharedAudioStrip) builds.peer++;
  };
  addTearDown(() => debugOnRebuildDirtyWidget = null);
  return builds;
}

/// Monta [home] con el repositorio falso, sin animaciones (el medidor queda
/// quieto y solo se repinta si cambia el nivel).
Future<void> _pump(
  WidgetTester tester,
  FakeShareAudioRepository repository,
  Widget home,
) async {
  LocaleSettings.setLocaleSync(AppLocale.es);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        shareAudioAvailableProvider.overrideWithValue(true),
        shareAudioRepositoryProvider.overrideWithValue(repository),
      ],
      child: TranslationProvider(
        child: MaterialApp(
          theme: AppTheme.dark,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: Scaffold(body: home),
        ),
      ),
    ),
  );
  await tester.pump();
}

/// Monta la franja del audio compartido.
Future<void> _strip(WidgetTester tester, FakeShareAudioRepository repository) =>
    _pump(
      tester,
      repository,
      Center(
        child: SharedAudioStrip(
          nameOf: (id) => id == 'ana' ? 'Ana' : id,
          colorOf: (_) => const Color(0xFF7FB7FF),
          now: () => _start.add(const Duration(seconds: 72)),
        ),
      ),
    );

/// Abre la hoja «Compartir audio» desde un botón.
Future<void> _sheet(
  WidgetTester tester,
  FakeShareAudioRepository repository,
) async {
  await _pump(
    tester,
    repository,
    Builder(
      builder: (context) => TextButton(
        onPressed: () => ShareAudioSheet.show(
          context,
          nameOf: (id) => id == 'ana' ? 'Ana' : id,
        ),
        child: const Text('abrir'),
      ),
    ),
  );
  await tester.tap(find.text('abrir'));
  await tester.pumpAndSettle();
}

/// Empieza a compartir [sharer] (`me` es este teléfono) con [listeners]
/// personas.
Future<void> _share(
  WidgetTester tester,
  FakeShareAudioRepository repository, {
  required String sharer,
  int listeners = 2,
}) async {
  repository.share.add(
    AudioShare(sharerId: sharer, mine: sharer == 'me', startedAt: _start),
  );
  repository.listeners.add(listeners);
  // Un cuadro para el estado del provider y otro para la franja.
  await tester.pump();
  await tester.pump();
}

/// Cambia el nivel cinco veces, de 0,1 a 0,5.
Future<void> _levels(
  WidgetTester tester,
  FakeShareAudioRepository repository,
) async {
  for (var i = 1; i <= 5; i++) {
    repository.level.add(i / 10);
    await tester.pump(const Duration(milliseconds: 100));
  }
}

SharedAudio _notifier(WidgetTester tester, Finder within) =>
    ProviderScope.containerOf(tester.element(within))
        .read(sharedAudioProvider.notifier);

FrButton _startButton(WidgetTester tester) =>
    tester.widget<FrButton>(find.byKey(const Key('share_audio_start')));

/// Cuenta las veces que se pinta el medidor de la franja propia mientras
/// corre [body].
Future<int> _meterPaints(
  WidgetTester tester,
  Future<void> Function() body,
) async {
  final meter = tester.renderObject(
    find.descendant(
      of: find.byKey(const Key('shared_audio_level')),
      matching: find.byType(CustomPaint),
    ),
  );
  var paints = 0;
  debugOnProfilePaint = (object) {
    if (identical(object, meter)) paints++;
  };
  try {
    await body();
  } finally {
    debugOnProfilePaint = null;
  }
  return paints;
}

void main() {
  testWidgets('AC1: la hoja no se reconstruye con el nivel, las personas, el '
      'volumen ni el silencio; sí cuando cambia quién comparte', (
    tester,
  ) async {
    final repository = FakeShareAudioRepository();
    await _sheet(tester, repository);
    await _share(tester, repository, sharer: 'me');
    await tester.pumpAndSettle();
    expect(_startButton(tester).label, 'Detener');
    final builds = _countBuilds();

    await _levels(tester, repository);
    repository.listeners.add(3);
    await tester.pump();
    final notifier = _notifier(tester, find.byType(ShareAudioSheet));
    unawaited(notifier.setVolume(0.4));
    await tester.pump();
    unawaited(notifier.toggleMuted());
    await tester.pump();
    expect(builds.sheet, 0);

    repository.share.add(
      AudioShare(sharerId: 'ana', mine: false, startedAt: _start),
    );
    await tester.pumpAndSettle();
    expect(builds.sheet, greaterThan(0));
    expect(find.byKey(const Key('share_audio_busy')), findsOneWidget);
    expect(
      find.textContaining(
        'Ana ya está compartiendo audio.',
        findRichText: true,
      ),
      findsOneWidget,
    );
    expect(_startButton(tester).label, 'Compartir audio');
    expect(_startButton(tester).onPressed, isNull);
  });

  testWidgets('AC1: la hoja se reconstruye mientras se pide el permiso', (
    tester,
  ) async {
    final repository = FakeShareAudioRepository()..startResult = null;
    await _sheet(tester, repository);
    expect(_startButton(tester).loading, isFalse);

    await tester.tap(find.byKey(const Key('share_audio_start')));
    await tester.pump();
    await tester.pump();
    expect(repository.calls, ['start']);
    expect(_startButton(tester).loading, isTrue);

    repository.starting!.complete(const Result.success(null));
    await tester.pumpAndSettle();
    expect(find.byType(ShareAudioSheet), findsNothing);
  });

  testWidgets('AC2: con este teléfono compartiendo, el nivel solo repinta el '
      'medidor, sin reconstruir la franja', (tester) async {
    final repository = FakeShareAudioRepository();
    await _strip(tester, repository);
    await _share(tester, repository, sharer: 'me', listeners: 4);
    expect(find.text('01:12 · 4 personas'), findsOneWidget);
    final builds = _countBuilds();

    final paints = await _meterPaints(
      tester,
      () => _levels(tester, repository),
    );
    expect(builds.strip, 0);
    expect(builds.own, 0);
    expect(paints, greaterThanOrEqualTo(5));
    final strip = find.byType(OwnSharedAudioStrip);
    expect(tester.widget<OwnSharedAudioStrip>(strip).level, 0.5);

    final notifier = _notifier(tester, find.byType(SharedAudioStrip));
    unawaited(notifier.setVolume(0.4));
    await tester.pump();
    unawaited(notifier.toggleMuted());
    await tester.pump();
    expect(builds.strip, 0);
    expect(builds.own, 0);

    repository.listeners.add(1);
    await tester.pump();
    await tester.pump();
    expect(builds.own, greaterThan(0));
    expect(find.text('01:12 · 1 persona'), findsOneWidget);
    expect(tester.widget<OwnSharedAudioStrip>(strip).level, 0.5);
  });

  testWidgets('AC2: la franja ajena no se reconstruye con el nivel ni las '
      'personas; sí con el volumen y el silencio', (tester) async {
    final repository = FakeShareAudioRepository();
    await _strip(tester, repository);
    await _share(tester, repository, sharer: 'ana');
    expect(find.text('Audio de Ana'), findsOneWidget);
    final builds = _countBuilds();

    await _levels(tester, repository);
    repository.listeners.add(3);
    await tester.pump();
    expect(builds.strip, 0);
    expect(builds.peer, 0);

    final notifier = _notifier(tester, find.byType(SharedAudioStrip));
    unawaited(notifier.setVolume(0.4));
    await tester.pump();
    expect(builds.peer, greaterThan(0));
    final strip = find.byType(PeerSharedAudioStrip);
    expect(tester.widget<PeerSharedAudioStrip>(strip).volume, 0.4);
    expect(tester.widget<PeerSharedAudioStrip>(strip).muted, isFalse);

    unawaited(notifier.toggleMuted());
    await tester.pump();
    expect(tester.widget<PeerSharedAudioStrip>(strip).muted, isTrue);
    expect(tester.widget<PeerSharedAudioStrip>(strip).volume, 0);
  });
}
