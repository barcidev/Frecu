import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:frecu/app/app.dart';
import 'package:frecu/app/router/app_router.dart';
import 'package:frecu/i18n/strings.g.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Application bootstrap & navigation', () {
    // AC3
    testWidgets(
      'mounts TranslationProvider, ProviderScope and AppRouter navigates to LobbyPage',
      (tester) async {
        // El sintonizador del inicio anima sin fin: con movimiento reducido
        // queda quieto y pumpAndSettle termina.
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        final router = AppRouter();

        await tester.pumpWidget(
          TranslationProvider(
            child: ProviderScope(child: FrecuApp(appRouter: router)),
          ),
        );

        await tester.pumpAndSettle();

        expect(find.text(t.lobby.createRoom), findsOneWidget);
        expect(find.text(t.lobby.scanQr), findsOneWidget);
      },
    );
  });
}
