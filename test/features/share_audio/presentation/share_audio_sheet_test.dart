// AC3: CUANDO se abre la hoja «Compartir audio» y nadie comparte ENTONCES dice qué se comparte y qué no, con el botón «Compartir audio» y «Android te pedirá permiso cada vez»; al tocarlo llama a `start()`: se cierra si se acepta, sigue abierta si se cancela y avisa si falla.
// AC9: CUANDO este teléfono ya comparte ENTONCES la hoja ofrece «Detener», que llama a `stop()`.
// AC4: CUANDO otra persona ya comparte ENTONCES la hoja dice «<Nombre> ya está compartiendo audio. Cuando termine podrás compartir el tuyo.» y el botón está desactivado.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/app/theme/app_theme.dart';
import 'package:frecu/core/design/widgets/fr_button.dart';
import 'package:frecu/core/error/failure.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/share_audio/domain/entities/audio_share.dart';
import 'package:frecu/features/share_audio/presentation/providers/share_audio_provider.dart';
import 'package:frecu/features/share_audio/presentation/providers/share_audio_repository_provider.dart';
import 'package:frecu/features/share_audio/presentation/widgets/share_audio_sheet.dart';
import 'package:frecu/i18n/strings.g.dart';

import 'share_audio_fake_repository.dart';

/// Abre la hoja desde un botón, con el repositorio falso.
Future<void> _open(
  WidgetTester tester,
  FakeShareAudioRepository repository,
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
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => ShareAudioSheet.show(
                  context,
                  nameOf: (id) => id == 'ana' ? 'Ana' : id,
                ),
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('abrir'));
  await tester.pumpAndSettle();
}

FrButton _startButton(WidgetTester tester) =>
    tester.widget<FrButton>(find.byKey(const Key('share_audio_start')));

void main() {
  testWidgets('AC3: dice qué se comparte y qué no, sin «solo en Android»', (
    tester,
  ) async {
    await _open(tester, FakeShareAudioRepository());

    expect(find.byType(ShareAudioSheet), findsOneWidget);
    expect(find.text('PARA TODA LA FRECU'), findsOneWidget);
    expect(find.text('Compartir audio'), findsWidgets);
    expect(
      find.text('Navegador, videos, juegos y la mayoría de apps'),
      findsOneWidget,
    );
    expect(
      find.text(
        'Apps que lo bloquean, como Spotify o Netflix: llegan en silencio',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Llamadas, notificaciones y las voces de la frecu'),
      findsOneWidget,
    );
    expect(find.text('Android te pedirá permiso cada vez'), findsOneWidget);
    expect(find.textContaining('solo en Android'), findsNothing);
    expect(_startButton(tester).label, 'Compartir audio');
    expect(_startButton(tester).onPressed, isNotNull);
  });

  testWidgets('AC3: al aceptar el permiso empieza y se cierra', (tester) async {
    final repository = FakeShareAudioRepository();
    await _open(tester, repository);

    await tester.tap(find.byKey(const Key('share_audio_start')));
    await tester.pumpAndSettle();

    expect(repository.calls, ['start']);
    expect(find.byType(ShareAudioSheet), findsNothing);
  });

  testWidgets('AC3: al cancelar el permiso la hoja sigue igual', (
    tester,
  ) async {
    final repository = FakeShareAudioRepository()
      ..startResult = const Result.failure(
        Failure.permissionDenied(permission: 'mediaProjection'),
      );
    await _open(tester, repository);

    await tester.tap(find.byKey(const Key('share_audio_start')));
    await tester.pumpAndSettle();

    expect(repository.calls, ['start']);
    expect(find.byType(ShareAudioSheet), findsOneWidget);
    expect(
      find.textContaining('No se pudo compartir', findRichText: true),
      findsNothing,
    );
    expect(_startButton(tester).onPressed, isNotNull);
  });

  testWidgets('AC3: si falla, la hoja lo dice', (tester) async {
    final repository = FakeShareAudioRepository()
      ..startResult = const Result.failure(Failure.network());
    await _open(tester, repository);

    await tester.tap(find.byKey(const Key('share_audio_start')));
    await tester.pumpAndSettle();

    expect(find.byType(ShareAudioSheet), findsOneWidget);
    expect(
      find.textContaining('No se pudo compartir el audio', findRichText: true),
      findsOneWidget,
    );
  });

  testWidgets('AC4: con otra persona compartiendo, dice quién y no deja '
      'compartir', (tester) async {
    final repository = FakeShareAudioRepository();
    await _open(tester, repository);

    repository.share.add(
      AudioShare(sharerId: 'ana', mine: false, startedAt: DateTime(2026)),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining(
        'Ana ya está compartiendo audio. Cuando termine podrás compartir el '
        'tuyo.',
        findRichText: true,
      ),
      findsOneWidget,
    );
    expect(_startButton(tester).onPressed, isNull);
    expect(find.text('Android te pedirá permiso cada vez'), findsNothing);

    await tester.tap(
      find.byKey(const Key('share_audio_start')),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    expect(repository.calls, isEmpty);
  });

  testWidgets('AC9: si este teléfono ya comparte, la hoja ofrece «Detener»', (
    tester,
  ) async {
    final repository = FakeShareAudioRepository();
    await _open(tester, repository);

    repository.share.add(
      AudioShare(sharerId: 'me', mine: true, startedAt: DateTime(2026)),
    );
    await tester.pumpAndSettle();
    expect(_startButton(tester).label, 'Detener');

    await tester.tap(find.byKey(const Key('share_audio_start')));
    await tester.pumpAndSettle();
    expect(repository.calls, ['stop']);
    expect(find.byType(ShareAudioSheet), findsNothing);
  });
}
