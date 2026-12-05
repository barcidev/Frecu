// La cuenta en la interfaz: el paso opcional de la bienvenida, la fila de
// Pro, la sección de Ajustes y la hoja para borrar la cuenta
// (docs/diseno/prototipo/cuenta.html).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/app/theme/app_theme.dart';
import 'package:frecu/core/design/widgets/fr_banner.dart';
import 'package:frecu/core/error/failure.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/account/domain/entities/auth_provider.dart';
import 'package:frecu/features/account/presentation/providers/account_provider.dart';
import 'package:frecu/features/account/presentation/widgets/account_settings_group.dart';
import 'package:frecu/features/account/presentation/widgets/pro_account_strip.dart';
import 'package:frecu/features/permissions/presentation/widgets/account_step.dart';
import 'package:frecu/features/pro/presentation/providers/pro_provider.dart';
import 'package:frecu/i18n/strings.g.dart';

import '../account_fakes.dart';

Future<void> _pump(
  WidgetTester tester,
  FakeAccountRepository repo,
  Widget child,
) async {
  await tester.binding.setSurfaceSize(const Size(400, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    TranslationProvider(
      child: ProviderScope(
        overrides: [
          accountRepositoryProvider.overrideWithValue(repo),
          proRepositoryProvider.overrideWithValue(FakeProStore()),
          proClockProvider.overrideWithValue(() => DateTime.utc(2026, 12, 5)),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(body: child),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.es));

  group('Paso de cuenta de la bienvenida', () {
    testWidgets('muestra los dos botones y «Ahora no» sigue sin cuenta', (
      tester,
    ) async {
      final repo = FakeAccountRepository(
        providers: const [AuthProvider.apple, AuthProvider.google],
      );
      var done = 0;
      await _pump(
        tester,
        repo,
        AccountStep(onBack: () {}, onDone: () => done++),
      );
      expect(find.text('Continuar con Apple'), findsOneWidget);
      expect(find.text('Continuar con Google'), findsOneWidget);
      // En iOS Apple va primero: el orden sigue a `providers`.
      final apple = tester.getTopLeft(find.byKey(const Key('sso_apple')));
      final google = tester.getTopLeft(find.byKey(const Key('sso_google')));
      expect(apple.dy, lessThan(google.dy));
      expect(find.text('02 / 04'), findsOneWidget);

      await tester.tap(find.byKey(const Key('account_step_not_now')));
      await tester.pump();
      expect(done, 1);
      expect(repo.signIns, isEmpty);
    });

    testWidgets('entrar avanza al nombre', (tester) async {
      final repo = FakeAccountRepository();
      var done = 0;
      await _pump(
        tester,
        repo,
        AccountStep(onBack: () {}, onDone: () => done++),
      );
      await tester.tap(find.byKey(const Key('sso_google')));
      await tester.pump();
      await tester.pump();
      expect(repo.signIns, [AuthProvider.google]);
      expect(done, 1);
    });

    testWidgets('sin internet avisa y no avanza', (tester) async {
      final repo = FakeAccountRepository()
        ..nextSignIn = const Result.failure(
          Failure.account(AccountFailureReason.network),
        );
      var done = 0;
      await _pump(
        tester,
        repo,
        AccountStep(onBack: () {}, onDone: () => done++),
      );
      await tester.tap(find.byKey(const Key('sso_apple')));
      await tester.pump();
      await tester.pump();
      expect(find.byType(FrBanner), findsOneWidget);
      expect(
        find.textContaining('Sin internet.', findRichText: true),
        findsOneWidget,
      );
      expect(done, 0);
    });

    testWidgets('cerrar la hoja de Google no muestra error', (tester) async {
      final repo = FakeAccountRepository()
        ..nextSignIn = const Result.failure(
          Failure.account(AccountFailureReason.cancelled),
        );
      await _pump(tester, repo, AccountStep(onBack: () {}, onDone: () {}));
      await tester.tap(find.byKey(const Key('sso_google')));
      await tester.pump();
      await tester.pump();
      expect(find.byType(FrBanner), findsNothing);
    });
  });

  group('Pro', () {
    testWidgets('sin sesión invita a entrar', (tester) async {
      await _pump(tester, FakeAccountRepository(), const ProAccountStrip());
      expect(find.text('Que tu Pro te siga'), findsOneWidget);
      await tester.tap(find.byKey(const Key('pro_account_enter')));
      await tester.pumpAndSettle();
      expect(find.text('Continuar con Google'), findsOneWidget);
    });

    testWidgets('con sesión dice en qué cuenta queda la compra', (
      tester,
    ) async {
      await _pump(
        tester,
        FakeAccountRepository(initial: googleAccount),
        const ProAccountStrip(),
      );
      expect(find.text('jorge.p@gmail.com'), findsOneWidget);
      expect(find.text('Pro quedará en esta cuenta'), findsOneWidget);
    });

    testWidgets('sin cuentas en la compilación no se muestra', (tester) async {
      await _pump(
        tester,
        FakeAccountRepository(providers: const []),
        const ProAccountStrip(),
      );
      expect(find.text('Que tu Pro te siga'), findsNothing);
    });
  });

  group('Ajustes', () {
    testWidgets('sin sesión ofrece entrar', (tester) async {
      await _pump(
        tester,
        FakeAccountRepository(),
        const SingleChildScrollView(child: AccountSettingsSection()),
      );
      expect(find.text('Entrar con tu cuenta'), findsOneWidget);
      expect(find.text('Borrar cuenta'), findsNothing);
    });

    testWidgets('con sesión cierra sesión', (tester) async {
      final repo = FakeAccountRepository(initial: googleAccount);
      await _pump(
        tester,
        repo,
        const SingleChildScrollView(child: AccountSettingsSection()),
      );
      expect(find.text('Jorge Palacio'), findsOneWidget);
      await tester.tap(find.byKey(const Key('account_settings_sign_out')));
      await tester.pumpAndSettle();
      expect(repo.signOuts, 1);
      expect(find.text('Entrar con tu cuenta'), findsOneWidget);
    });

    testWidgets('borrar la cuenta pide confirmar y la borra', (tester) async {
      final repo = FakeAccountRepository(initial: googleAccount);
      await _pump(
        tester,
        repo,
        const SingleChildScrollView(child: AccountSettingsSection()),
      );
      await tester.tap(find.byKey(const Key('account_settings_delete')));
      await tester.pumpAndSettle();
      expect(find.text('¿Borrar tu cuenta de Frecu?'), findsOneWidget);
      expect(repo.deletes, 0);

      await tester.tap(find.byKey(const Key('account_delete_confirm')));
      await tester.pumpAndSettle();
      expect(repo.deletes, 1);
      expect(find.text('¿Borrar tu cuenta de Frecu?'), findsNothing);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('si borrar falla, la hoja sigue abierta', (tester) async {
      final repo = FakeAccountRepository(initial: googleAccount)
        ..nextDelete = const Result.failure(
          Failure.account(AccountFailureReason.network),
        );
      await _pump(
        tester,
        repo,
        const SingleChildScrollView(child: AccountSettingsSection()),
      );
      await tester.tap(find.byKey(const Key('account_settings_delete')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('account_delete_confirm')));
      await tester.pumpAndSettle();
      expect(find.text('¿Borrar tu cuenta de Frecu?'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
    });
  });
}
