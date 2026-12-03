// AC3: CUANDO cambia un dato del `MediaQuery` que la hoja no usa (p. ej. el formato de 24 h) con una hoja abierta ENTONCES la transición de `FrSheetRoute` no se reconstruye (prueba que cuenta los `build`); CUANDO cambian los rellenos del sistema o el teclado ENTONCES la hoja se recoloca como hoy: arriba 8 px más el relleno, abajo 8 px más el `viewPadding` y el teclado.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/app/theme/app_theme.dart';
import 'package:frecu/core/design/widgets/fr_sheet.dart';

/// Pantalla de 800 × 600 con muesca arriba y barra de gestos abajo.
const _base = MediaQueryData(
  size: Size(800, 600),
  padding: EdgeInsets.only(top: 24, bottom: 34),
  viewPadding: EdgeInsets.only(top: 24, bottom: 34),
);

/// Abre una hoja bajo un `MediaQuery` que la prueba cambia con [media].
Future<void> _open(
  WidgetTester tester,
  ValueNotifier<MediaQueryData> media,
) async {
  final navigator = GlobalKey<NavigatorState>();
  await tester.pumpWidget(
    MaterialApp(
      navigatorKey: navigator,
      theme: AppTheme.dark,
      builder: (context, child) => ValueListenableBuilder<MediaQueryData>(
        valueListenable: media,
        builder: (context, data, _) => MediaQuery(data: data, child: child!),
      ),
      home: const SizedBox.expand(),
    ),
  );
  unawaited(
    navigator.currentState!.push(
      FrSheetRoute<void>(
        builder: (_) => const FrSheet(title: 'Invitar', children: [Text('QR')]),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Elementos de la transición de la hoja: los `ListenableBuilder` (y
/// `AnimatedBuilder`) entre la hoja y su navegador.
Set<Element> _transition(WidgetTester tester) {
  final found = <Element>{};
  tester.element(find.byType(FrSheet)).visitAncestorElements((element) {
    if (element.widget is ListenableBuilder) found.add(element);
    return element.widget is! Navigator;
  });
  return found;
}

/// Relleno con que la ruta coloca la hoja.
Finder _padding(EdgeInsets padding) => find.byWidgetPredicate(
  (widget) => widget is Padding && widget.padding == padding,
);

void main() {
  testWidgets('AC3: un dato del MediaQuery que la hoja no usa no reconstruye '
      'su transición', (tester) async {
    final media = ValueNotifier(_base);
    addTearDown(media.dispose);
    await _open(tester, media);
    final transition = _transition(tester);
    expect(transition, isNotEmpty);
    var builds = 0;
    debugOnRebuildDirtyWidget = (element, _) {
      if (transition.contains(element)) builds++;
    };
    addTearDown(() => debugOnRebuildDirtyWidget = null);

    media.value = _base.copyWith(alwaysUse24HourFormat: true);
    await tester.pump();

    expect(builds, 0);
    expect(find.byType(FrSheet), findsOneWidget);
    expect(_padding(const EdgeInsets.fromLTRB(8, 32, 8, 42)), findsOneWidget);
  });

  testWidgets('AC3: la hoja se recoloca con el teclado y los rellenos', (
    tester,
  ) async {
    final media = ValueNotifier(_base);
    addTearDown(media.dispose);
    await _open(tester, media);

    expect(_padding(const EdgeInsets.fromLTRB(8, 32, 8, 42)), findsOneWidget);
    expect(tester.getRect(find.byType(FrSheet)).bottom, 600 - 42);

    media.value = _base.copyWith(
      padding: const EdgeInsets.only(top: 24),
      viewInsets: const EdgeInsets.only(bottom: 100),
    );
    await tester.pump();

    expect(_padding(const EdgeInsets.fromLTRB(8, 32, 8, 142)), findsOneWidget);
    expect(tester.getRect(find.byType(FrSheet)).bottom, 600 - 142);

    media.value = _base.copyWith(
      padding: const EdgeInsets.only(top: 48, bottom: 34),
      viewPadding: const EdgeInsets.only(top: 48, bottom: 34),
    );
    await tester.pump();

    expect(_padding(const EdgeInsets.fromLTRB(8, 56, 8, 42)), findsOneWidget);
    expect(tester.getRect(find.byType(FrSheet)).bottom, 600 - 42);
  });
}
