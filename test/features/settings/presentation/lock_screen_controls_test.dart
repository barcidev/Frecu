// AC4: CUANDO se consultan o modifican las preferencias ENTONCES `Preferences.lockScreenControls` tiene valor por defecto `true`, se persiste en `'settings.lock_screen_controls'` mediante `PreferencesRepository.setLockScreenControls(bool enabled)` y se expone en `PreferencesNotifier.setLockScreenControls(bool enabled)`.
// AC5: CUANDO se abre `SettingsPage` ENTONCES aparece el interruptor «Controles en pantalla bloqueada» (con traducciones `es` y `en` desde slang) conectado a `preferencesProvider`, encendido por defecto, y al cambiarlo se persiste o avisa con `FrToast` si falla el guardado.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/app/app.dart';
import 'package:frecu/app/router/app_router.dart';
import 'package:frecu/app/router/app_router.gr.dart';
import 'package:frecu/bootstrap.dart';
import 'package:frecu/core/design/widgets/fr_toast.dart';
import 'package:frecu/core/design/widgets/fr_toggle.dart';
import 'package:frecu/features/settings/data/repositories/preferences_repository_impl.dart';
import 'package:frecu/features/settings/domain/entities/preferences.dart';
import 'package:frecu/features/settings/presentation/providers/preferences_provider.dart';
import 'package:frecu/features/settings/presentation/widgets/settings_group.dart';
import 'package:frecu/i18n/strings.g.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

/// Almacenamiento que lee bien pero falla al guardar.
final class _FailingWrites extends InMemorySharedPreferencesAsync {
  _FailingWrites() : super.empty();

  @override
  Future<bool> setString(
    String key,
    String value,
    SharedPreferencesOptions options,
  ) async => throw StateError('No se pudo guardar $key');
}

Future<void> _openSettings(WidgetTester tester) async {
  tester.view
    ..physicalSize = const Size(1170, 2532)
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

  final container = await createAppContainer();
  addTearDown(container.dispose);
  final router = AppRouter();
  await tester.pumpWidget(
    TranslationProvider(
      child: UncontrolledProviderScope(
        container: container,
        child: FrecuApp(appRouter: router),
      ),
    ),
  );
  await tester.pumpAndSettle();

  unawaited(router.push(const SettingsRoute()));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    LocaleSettings.setLocaleSync(AppLocale.es);
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    FlutterSecureStorage.setMockInitialValues({});
  });

  tearDown(() => LocaleSettings.setLocaleSync(AppLocale.es));

  group('Controles en pantalla bloqueada', () {
    test('AC4: PreferencesNotifier.setLockScreenControls persiste y conserva '
        'el estado anterior si el guardado falla', () async {
      final container = ProviderContainer.test();
      expect(
        (await container.read(preferencesProvider.future)).lockScreenControls,
        isTrue,
      );

      final notifier = container.read(preferencesProvider.notifier);
      expect((await notifier.setLockScreenControls(false)).isSuccess, isTrue);
      expect(
        container.read(preferencesProvider).value?.lockScreenControls,
        isFalse,
      );

      final reopened = ProviderContainer.test();
      expect(
        (await reopened.read(preferencesProvider.future)).lockScreenControls,
        isFalse,
      );

      SharedPreferencesAsyncPlatform.instance = _FailingWrites();
      final failing = ProviderContainer.test();
      await failing.read(preferencesProvider.future);
      expect(
        (await failing
                .read(preferencesProvider.notifier)
                .setLockScreenControls(false))
            .isFailure,
        isTrue,
      );
      expect(
        failing.read(preferencesProvider).value?.lockScreenControls,
        const Preferences().lockScreenControls,
      );
    });

    testWidgets('AC5: Ajustes muestra el interruptor encendido por defecto y '
        'al tocarlo se apaga y se guarda', (tester) async {
      await _openSettings(tester);

      final row = find.byWidgetPredicate(
        (widget) =>
            widget is SettingsRow &&
            widget.title == t.settings.lockScreenControls.title &&
            widget.subtitle == t.settings.lockScreenControls.subtitle,
      );
      expect(row, findsOneWidget);

      final toggle = find.byKey(const Key('lock_screen_controls_toggle'));
      expect(toggle, findsOneWidget);
      expect(tester.widget<FrToggle>(toggle).value, isTrue);

      await tester.ensureVisible(toggle);
      await tester.pumpAndSettle();
      await tester.tap(toggle);
      await tester.pumpAndSettle();

      expect(tester.widget<FrToggle>(toggle).value, isFalse);
      final saved = await tester.runAsync(
        () => PreferencesRepositoryImpl(
          preferences: SharedPreferencesAsync(),
        ).load(),
      );
      expect(saved?.dataOrNull?.lockScreenControls, isFalse);
    });

    testWidgets('AC5: en inglés el interruptor usa la traducción en', (
      tester,
    ) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.en));
      await _openSettings(tester);

      expect(find.text('Lock screen controls'), findsOneWidget);
      expect(
        find.text('Lets you talk and mute without unlocking your phone.'),
        findsOneWidget,
      );
    });

    testWidgets('AC5: si no se puede guardar muestra FrToast y conserva el '
        'valor del interruptor', (tester) async {
      SharedPreferencesAsyncPlatform.instance = _FailingWrites();
      await _openSettings(tester);

      final toggle = find.byKey(const Key('lock_screen_controls_toggle'));
      await tester.ensureVisible(toggle);
      await tester.pumpAndSettle();
      await tester.tap(toggle);
      await tester.pumpAndSettle();

      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is FrToast && widget.message == t.settings.saveError,
        ),
        findsOneWidget,
      );
      expect(tester.widget<FrToggle>(toggle).value, isTrue);

      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    });
  });
}
