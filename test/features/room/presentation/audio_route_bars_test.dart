// AC1: CUANDO alguien habla y la pastilla de ruta anima sus tres barras ENTONCES ningún widget se reconstruye con cada tic (prueba que cuenta los `build`) y las barras se repintan con el bucle detrás de su propio `RepaintBoundary`; en reposo (en `tx4`) o con movimiento reducido (en la señal) quedan quietas al 30 % de sus 14 px, como hoy.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/app/theme/app_theme.dart';
import 'package:frecu/core/design/tokens/fr_colors.dart';
import 'package:frecu/features/room/domain/entities/audio_route.dart';
import 'package:frecu/features/room/presentation/widgets/mic_control_section.dart';
import 'package:frecu/i18n/strings.g.dart';

/// Monta la pastilla de ruta; [active] si alguien habla y [reduceMotion]
/// con movimiento reducido.
Future<void> _pump(
  WidgetTester tester, {
  required bool active,
  bool reduceMotion = false,
}) async {
  LocaleSettings.setLocaleSync(AppLocale.es);
  await tester.pumpWidget(
    TranslationProvider(
      child: MaterialApp(
        theme: AppTheme.dark,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(disableAnimations: reduceMotion),
          child: child!,
        ),
        home: Scaffold(
          body: Center(
            child: AudioRoutePill(
              route: AudioRoute.speaker,
              active: active,
              onPressed: () {},
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

/// Lo que pinta las barras.
RenderObject _bars(WidgetTester tester) => tester.renderObject(
  find.descendant(
    of: find.byKey(const Key('audio_route_bars')),
    matching: find.byType(CustomPaint),
  ),
);

/// Barra [i] quieta, al 30 % de sus 14 px y apoyada abajo.
RRect _stillBar(int i) {
  const height = 14 * 0.3;
  return RRect.fromRectAndRadius(
    Rect.fromLTWH(i * 5.0, 14 - height, 3, height),
    const Radius.circular(2),
  );
}

/// Pasa [count] cuadros contando los `build` de cualquier widget y las
/// veces que se pintan las barras.
Future<({int builds, int paints})> _frames(
  WidgetTester tester, [
  int count = 30,
]) async {
  final bars = _bars(tester);
  var builds = 0;
  var paints = 0;
  debugOnRebuildDirtyWidget = (_, _) => builds++;
  debugOnProfilePaint = (object) {
    if (identical(object, bars)) paints++;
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

void main() {
  testWidgets('AC1: mientras alguien habla, las barras se repintan con cada '
      'tic sin reconstruir widgets, detrás de su RepaintBoundary', (
    tester,
  ) async {
    await _pump(tester, active: true);

    final frames = await _frames(tester);

    expect(frames.builds, 0);
    expect(frames.paints, greaterThanOrEqualTo(25));
    expect(_bars(tester).parent, isA<RenderRepaintBoundary>());
  });

  testWidgets('AC1: en reposo quedan quietas al 30 % en tx4', (tester) async {
    await _pump(tester, active: false);
    const color = FrColors.dark;

    expect(
      _bars(tester),
      paints
        ..rrect(rrect: _stillBar(0), color: color.tx4)
        ..rrect(rrect: _stillBar(1), color: color.tx4)
        ..rrect(rrect: _stillBar(2), color: color.tx4),
    );
    final frames = await _frames(tester);
    expect(frames.builds, 0);
    expect(frames.paints, 0);
  });

  testWidgets('AC1: con movimiento reducido quedan quietas al 30 % en la '
      'señal aunque alguien hable', (tester) async {
    await _pump(tester, active: true, reduceMotion: true);
    const color = FrColors.dark;

    expect(
      _bars(tester),
      paints
        ..rrect(rrect: _stillBar(0), color: color.signalFg)
        ..rrect(rrect: _stillBar(1), color: color.signalFg)
        ..rrect(rrect: _stillBar(2), color: color.signalFg),
    );
    final frames = await _frames(tester);
    expect(frames.builds, 0);
    expect(frames.paints, 0);
  });
}
