// AC5: CUANDO la sala queda tapada por otra ruta, en un `TickerMode` apagado o con la app en segundo plano ENTONCES los `FrLoop` detienen su `Ticker` y lo reanudan al volver, sin saltos en la animación; las pinturas con `MaskFilter.blur` estáticas quedan detrás de un `RepaintBoundary` que no se repinta con cada tic.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/core/design/motion/reduced_motion.dart';

/// Monta un `FrLoop` dentro de un [TickerMode] y guarda su tiempo en
/// `seconds`.
Future<void> _pumpLoop(
  WidgetTester tester,
  void Function(ValueListenable<double>) onSeconds, {
  bool enabled = true,
}) => tester.pumpWidget(
  TickerMode(
    enabled: enabled,
    child: FrLoop(
      builder: (context, seconds) {
        onSeconds(seconds);
        return const SizedBox();
      },
    ),
  ),
);

void main() {
  group('FrLoop', () {
    testWidgets('AC5: con TickerMode apagado se detiene y al volver sigue '
        'desde el mismo tiempo, sin saltos', (tester) async {
      late ValueListenable<double> seconds;
      await _pumpLoop(tester, (s) => seconds = s);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      final before = seconds.value;
      expect(before, greaterThan(0.9));

      await _pumpLoop(tester, (s) => seconds = s, enabled: false);
      expect(tester.binding.transientCallbackCount, 0);
      await tester.pump(const Duration(seconds: 5));
      expect(seconds.value, before);

      await _pumpLoop(tester, (s) => seconds = s);
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 500));
      expect(seconds.value, greaterThan(before));
      expect(seconds.value, lessThan(before + 1));
    });

    testWidgets('AC5: en segundo plano se detiene y al volver a primer plano '
        'sigue desde el mismo tiempo', (tester) async {
      late ValueListenable<double> seconds;
      await _pumpLoop(tester, (s) => seconds = s);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      final before = seconds.value;
      expect(tester.binding.transientCallbackCount, 0);
      await tester.pump(const Duration(seconds: 5));
      expect(seconds.value, before);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 500));
      expect(seconds.value, greaterThan(before));
      expect(seconds.value, lessThan(before + 1));
    });

    testWidgets('AC5: tapado por otra ruta se detiene', (tester) async {
      late ValueListenable<double> seconds;
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          home: FrLoop(
            builder: (context, s) {
              seconds = s;
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));

      navigator.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => const SizedBox()),
      );
      await tester.pumpAndSettle();
      final before = seconds.value;
      await tester.pump(const Duration(seconds: 5));
      expect(seconds.value, before);
      expect(tester.binding.transientCallbackCount, 0);

      navigator.currentState!.pop();
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(seconds.value, greaterThan(before));
      expect(seconds.value, lessThan(before + 1.5));
    });
  });
}
