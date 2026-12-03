// AC2: CUANDO la intro avanza fuera de los tramos en que aparecen la marca y el pie ENTONCES no se reconstruye ningún widget de la intro (prueba que cuenta los `build`) y la portadora, detrás de su `RepaintBoundary`, se repinta en cada cuadro; la marca y el pie siguen ocultos antes de su tramo y del todo visibles después, y con movimiento reducido todo queda en el último cuadro.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/app/intro/frecu_intro.dart';
import 'package:frecu/app/theme/app_theme.dart';
import 'package:frecu/features/settings/presentation/providers/app_version_provider.dart';
import 'package:frecu/i18n/strings.g.dart';

/// Abre la intro sobre una pantalla vacía, con la versión 0.1.0;
/// [reduceMotion] pide movimiento reducido.
Future<void> _pump(WidgetTester tester, {bool reduceMotion = false}) async {
  LocaleSettings.setLocaleSync(AppLocale.es);
  if (reduceMotion) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }
  await tester.pumpWidget(
    ProviderScope(
      overrides: [appVersionProvider.overrideWith((ref) async => '0.1.0')],
      child: TranslationProvider(
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const FrecuIntroGate(child: SizedBox.expand()),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

/// Lo que pinta la portadora.
RenderObject _carrier(WidgetTester tester) =>
    tester.renderObject(find.byKey(const Key('frecu_intro_carrier')));

/// Pasa [count] cuadros contando los `build` de cualquier widget y las
/// veces que se pinta la portadora.
Future<({int builds, int paints})> _frames(
  WidgetTester tester, [
  int count = 60,
]) async {
  final carrier = _carrier(tester);
  var builds = 0;
  var paints = 0;
  debugOnRebuildDirtyWidget = (_, _) => builds++;
  debugOnProfilePaint = (object) {
    if (identical(object, carrier)) paints++;
  };
  try {
    for (var i = 0; i < count; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  } finally {
    debugOnRebuildDirtyWidget = null;
    debugOnProfilePaint = null;
  }
  return (builds: builds, paints: paints);
}

/// Opacidad visible de [text]: producto de sus `Opacity` y `FadeTransition`
/// y las de sus ancestros.
double _opacityOf(WidgetTester tester, String text) {
  var value = 1.0;
  tester.element(find.text(text)).visitAncestorElements((ancestor) {
    final widget = ancestor.widget;
    if (widget is Opacity) value *= widget.opacity;
    if (widget is FadeTransition) value *= widget.opacity.value;
    return true;
  });
  return value;
}

void main() {
  testWidgets('AC2: antes de la marca la portadora se repinta en cada cuadro '
      'sin reconstruir widgets, detrás de su RepaintBoundary', (tester) async {
    await _pump(tester);

    // De 0,1 s a 1,06 s: antes de los tramos de la marca y el pie.
    final frames = await _frames(tester);

    expect(frames.builds, 0);
    expect(frames.paints, greaterThanOrEqualTo(55));
    expect(_carrier(tester).parent, isA<RenderRepaintBoundary>());
  });

  testWidgets('AC2: la marca y el pie aparecen en sus tramos', (tester) async {
    await _pump(tester);
    await tester.pump(const Duration(milliseconds: 1900));

    // A los 2 s todavía no aparecen.
    expect(_opacityOf(tester, 'Voz de grupo. Sin internet.'), 0);
    expect(_opacityOf(tester, 'MALLA P2P'), 0);

    for (var i = 0; i < 80; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }

    // A los 3,28 s se ven del todo.
    expect(_opacityOf(tester, 'Voz de grupo. Sin internet.'), 1);
    expect(_opacityOf(tester, 'MALLA P2P'), 1);
  });

  testWidgets('AC2: con movimiento reducido queda en el último cuadro, sin '
      'reconstruirse ni repintarse', (tester) async {
    await _pump(tester, reduceMotion: true);

    expect(_opacityOf(tester, 'Voz de grupo. Sin internet.'), 1);
    expect(_opacityOf(tester, 'MALLA P2P'), 1);
    final frames = await _frames(tester, 30);
    expect(frames.builds, 0);
    expect(frames.paints, 0);
  });
}
