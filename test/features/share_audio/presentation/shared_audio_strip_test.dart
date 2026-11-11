// AC9: CUANDO este teléfono comparte ENTONCES la franja propia muestra su nivel, «Compartes el audio», «mm:ss · N personas» y «Detener», que llama a `stop()`; con `ducked`, «Baja mientras alguien habla».
// AC10: CUANDO otra persona comparte ENTONCES la franja ajena muestra su firma, «Audio de <Nombre>», el deslizador y el botón de silenciar; CUANDO nadie comparte ENTONCES no hay franja.
// AC11: CUANDO quien escucha mueve el volumen o toca silenciar ENTONCES solo se llama a `setVolume` o `setMuted`; silenciado, el deslizador marca 0 y el botón dice «Activar».
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/app/theme/app_theme.dart';
import 'package:frecu/core/design/icons/fr_icons.dart';
import 'package:frecu/core/design/widgets/fr_icon_button.dart';
import 'package:frecu/core/design/widgets/signal_signature.dart';
import 'package:frecu/features/share_audio/domain/entities/audio_share.dart';
import 'package:frecu/features/share_audio/presentation/providers/share_audio_provider.dart';
import 'package:frecu/features/share_audio/presentation/providers/share_audio_repository_provider.dart';
import 'package:frecu/features/share_audio/presentation/widgets/shared_audio_strip.dart';
import 'package:frecu/i18n/strings.g.dart';

import 'share_audio_fake_repository.dart';

final _start = DateTime(2026, 11, 11, 20);
final _now = _start.add(const Duration(seconds: 72));
const _anaColor = Color(0xFF7FB7FF);

/// Monta la franja con el repositorio falso, sin animaciones.
Future<void> _pump(
  WidgetTester tester,
  FakeShareAudioRepository repository, {
  bool ducked = false,
}) async {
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
          home: Scaffold(
            body: Center(
              child: SharedAudioStrip(
                nameOf: (id) => id == 'ana' ? 'Ana' : id,
                colorOf: (_) => _anaColor,
                ducked: ducked,
                now: () => _now,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

Future<void> _share(
  WidgetTester tester,
  FakeShareAudioRepository repository, {
  required bool mine,
  int listeners = 0,
}) async {
  repository.share.add(
    AudioShare(sharerId: mine ? 'me' : 'ana', mine: mine, startedAt: _start),
  );
  repository.listeners.add(listeners);
  repository.level.add(0.5);
  // Un cuadro para el estado del provider y otro para la franja.
  await tester.pump();
  await tester.pump();
}

FrIconButton _muteButton(WidgetTester tester) =>
    tester.widget<FrIconButton>(find.byKey(const Key('shared_audio_mute')));

void main() {
  testWidgets('AC10: sin audio compartido no hay franja', (tester) async {
    await _pump(tester, FakeShareAudioRepository());

    expect(find.byType(OwnSharedAudioStrip), findsNothing);
    expect(find.byType(PeerSharedAudioStrip), findsNothing);
  });

  testWidgets('AC9: la franja propia muestra nivel, tiempo, personas y '
      '«Detener»', (tester) async {
    final repository = FakeShareAudioRepository();
    await _pump(tester, repository);
    await _share(tester, repository, mine: true, listeners: 4);

    expect(find.byType(OwnSharedAudioStrip), findsOneWidget);
    expect(find.byKey(const Key('shared_audio_level')), findsOneWidget);
    expect(
      tester
          .widget<OwnSharedAudioStrip>(find.byType(OwnSharedAudioStrip))
          .level,
      0.5,
    );
    expect(find.text('Compartes el audio'), findsOneWidget);
    expect(find.text('01:12 · 4 personas'), findsOneWidget);
    expect(find.text('Detener'), findsOneWidget);

    repository.listeners.add(1);
    await tester.pump();
    await tester.pump();
    expect(find.text('01:12 · 1 persona'), findsOneWidget);

    await tester.tap(find.byKey(const Key('shared_audio_stop')));
    await tester.pump();
    expect(repository.calls, ['stop']);
  });

  testWidgets('AC9: mientras alguien habla dice que baja', (tester) async {
    final repository = FakeShareAudioRepository();
    await _pump(tester, repository, ducked: true);
    await _share(tester, repository, mine: true, listeners: 4);

    expect(find.text('Baja mientras alguien habla'), findsOneWidget);
    expect(find.text('01:12 · 4 personas'), findsNothing);
  });

  testWidgets('AC10: la franja ajena muestra firma, nombre, volumen y '
      'silenciar', (tester) async {
    final repository = FakeShareAudioRepository();
    await _pump(tester, repository);
    await _share(tester, repository, mine: false);

    expect(find.byType(PeerSharedAudioStrip), findsOneWidget);
    final signature = tester.widget<SignalSignature>(
      find.byType(SignalSignature),
    );
    expect(signature.name, 'Ana');
    expect(signature.color, _anaColor);
    expect(find.text('Audio de Ana'), findsOneWidget);
    expect(find.byType(Slider), findsOneWidget);
    expect(tester.widget<Slider>(find.byType(Slider)).value, 1);
    expect(_muteButton(tester).semanticLabel, 'Silenciar');
    expect(find.bySemanticsLabel('Volumen del audio de Ana'), findsOneWidget);
  });

  testWidgets('AC11: el volumen y el silencio solo cambian este teléfono', (
    tester,
  ) async {
    final repository = FakeShareAudioRepository();
    await _pump(tester, repository);
    await _share(tester, repository, mine: false);

    tester.widget<Slider>(find.byType(Slider)).onChanged!(0.3);
    await tester.pump();
    expect(tester.widget<Slider>(find.byType(Slider)).value, 0.3);

    await tester.tap(find.byKey(const Key('shared_audio_mute')));
    await tester.pump();

    expect(tester.widget<Slider>(find.byType(Slider)).value, 0);
    expect(_muteButton(tester).semanticLabel, 'Activar');
    expect(_muteButton(tester).variant, FrIconButtonVariant.muted);
    expect(_muteButton(tester).drawnIcon, FrIcons.volOff);
    expect(repository.calls, ['setVolume 0.3', 'setMuted true']);

    await tester.tap(find.byKey(const Key('shared_audio_mute')));
    await tester.pump();
    expect(tester.widget<Slider>(find.byType(Slider)).value, 0.3);
    expect(_muteButton(tester).semanticLabel, 'Silenciar');
    expect(repository.calls, [
      'setVolume 0.3',
      'setMuted true',
      'setMuted false',
    ]);
  });
}
