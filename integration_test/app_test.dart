import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/lobby/presentation/pages/lobby_page.dart';
import 'package:frecu/features/permissions/presentation/pages/permissions_page.dart';
import 'package:frecu/main.dart' as app;
import 'package:integration_test/integration_test.dart';

/// Tiempo máximo para pasar la intro y abrir la primera pantalla.
const _firstScreenTimeout = Duration(seconds: 20);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('AC1: la app real arranca y llega a su primera pantalla', (
    tester,
  ) async {
    // `bootstrap` reemplaza el manejador de errores de Flutter; se restaura
    // al terminar para que el binding de pruebas no lo dé por fallo.
    final originalOnError = FlutterError.onError;
    addTearDown(() => FlutterError.onError = originalOnError);

    app.main();

    // La app tiene animaciones en bucle: se avanza con `pump` hasta ver la
    // primera pantalla en vez de esperar a que se asiente.
    final firstScreen = find.byWidgetPredicate(
      (widget) => widget is PermissionsPage || widget is LobbyPage,
    );
    final deadline = DateTime.now().add(_firstScreenTimeout);
    while (firstScreen.evaluate().isEmpty &&
        DateTime.now().isBefore(deadline)) {
      await tester.pump(const Duration(milliseconds: 200));
    }

    expect(firstScreen, findsOneWidget);
  });
}
