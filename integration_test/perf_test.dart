// Prueba de rendimiento con la app real: recorre escenas con nombre y
// resume, por escena, los tiempos de build y raster de cada frame.
//
// Se mide en modo profile en un teléfono real que ya pasó el recorrido de la
// primera vez (ver `docs/fases.md`):
//
//   flutter drive --profile --driver=test_driver/perf_driver.dart \
//     --target=integration_test/perf_test.dart -d <id>

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/app/intro/frecu_intro.dart';
import 'package:frecu/core/design/widgets/fr_button.dart';
import 'package:frecu/core/design/widgets/fr_icon_button.dart';
import 'package:frecu/features/lobby/presentation/pages/lobby_page.dart';
import 'package:frecu/features/permissions/presentation/pages/permissions_page.dart';
import 'package:frecu/features/settings/presentation/pages/settings_page.dart';
import 'package:frecu/i18n/strings.g.dart';
import 'package:frecu/main.dart' as app;
import 'package:integration_test/integration_test.dart';

/// Tiempo máximo para pasar la intro y abrir la primera pantalla.
const _firstScreenTimeout = Duration(seconds: 20);

/// Tiempo máximo para que se quite la intro o aparezca un botón.
const _findTimeout = Duration(seconds: 10);

/// Tiempo máximo para recibir los `FrameTiming` del último frame: el motor
/// los entrega en lotes.
const _flushTimeout = Duration(seconds: 5);

/// Paso con el que se avanza mientras se espera: la app tiene bucles y nunca
/// se asienta.
const _step = Duration(milliseconds: 100);

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('AC1, AC2: recorre las escenas y resume sus frames', (
    tester,
  ) async {
    // `bootstrap` reemplaza el manejador de errores de Flutter; se restaura
    // al terminar para que el binding de pruebas no lo dé por fallo.
    final originalOnError = FlutterError.onError;
    addTearDown(() => FlutterError.onError = originalOnError);
    // Frames al ritmo del vsync, como en la app normal.
    binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

    final recorder = _FrameRecorder(binding)..start();
    addTearDown(recorder.stop);

    app.main();

    final firstScreen = find.byWidgetPredicate(
      (widget) => widget is PermissionsPage || widget is LobbyPage,
    );
    await _waitFor(
      tester,
      firstScreen,
      'la primera pantalla',
      _firstScreenTimeout,
    );

    if (find.byType(PermissionsPage).evaluate().isNotEmpty) {
      const message =
          'La app abrió el recorrido de la primera vez (bienvenida y '
          'permisos): pásalo a mano en el teléfono y vuelve a correr la '
          'prueba. No se midió nada.';
      debugPrint('perf_test: $message');
      binding.reportData = <String, dynamic>{
        'skipped': 'onboarding',
        'message': message,
      };
      return;
    }

    await _waitFor(
      tester,
      find.byType(FrecuIntro),
      'el fin de la intro',
      _findTimeout,
      gone: true,
    );

    final scenes = _Scenes(tester, recorder);

    await scenes.run('inicio_reposo', const Duration(seconds: 2));
    await scenes.tap(
      'onda_crear_frecu',
      _button(() => t.lobby.createRoom),
      '«Crear frecu»',
      const Duration(milliseconds: 1500),
    );
    await scenes.tap(
      'paso1_a_paso2',
      _button(() => t.lobby.newRoom.reach.kContinue),
      '«Seguir» del paso 1',
      const Duration(milliseconds: 1200),
    );
    await scenes.tap(
      'volver_a_paso1',
      _iconButton(() => t.lobby.newRoom.back),
      'Atrás del paso 2',
      const Duration(milliseconds: 1200),
    );
    await scenes.tap(
      'volver_al_inicio',
      _iconButton(() => t.lobby.newRoom.back),
      'Atrás del paso 1',
      const Duration(milliseconds: 1500),
    );
    await scenes.tap(
      'ajustes_entrar',
      _iconButton(() => t.lobby.settings),
      'Ajustes del inicio',
      const Duration(milliseconds: 1200),
    );

    final settingsList = find
        .descendant(
          of: find.byType(SettingsPage),
          matching: find.byType(Scrollable),
        )
        .first;
    await _waitFor(tester, settingsList, 'la lista de Ajustes', _findTimeout);
    await scenes.run(
      'ajustes_desplazar',
      const Duration(milliseconds: 3500),
      () async {
        await tester.timedDrag(
          settingsList,
          const Offset(0, -500),
          const Duration(milliseconds: 500),
        );
        await _pumpFor(tester, const Duration(milliseconds: 1200));
        await tester.timedDrag(
          settingsList,
          const Offset(0, 500),
          const Duration(milliseconds: 500),
        );
      },
    );

    await scenes.tap(
      'ajustes_volver',
      _iconButton(() => t.settings.back),
      'Atrás de Ajustes',
      const Duration(milliseconds: 1200),
    );

    await recorder.flush(tester);
    final report = _Report(
      mode: kProfileMode
          ? 'profile'
          : kReleaseMode
          ? 'release'
          : 'debug',
      platform: defaultTargetPlatform.name,
      refreshRate: tester.view.display.refreshRate,
      scenes: {
        for (final scene in scenes.windows)
          scene.name: _Summary.of(recorder.between(scene.after, scene.upTo)),
      },
    );
    binding.reportData = report.toJson();
    report.table().split('\n').forEach(debugPrint);

    for (final MapEntry(key: name, value: summary) in report.scenes.entries) {
      expect(
        summary.frames,
        greaterThan(0),
        reason: 'La escena $name no recibió ningún FrameTiming',
      );
    }
  });
}

/// Botón de Portadora con la etiqueta [label] (texto de `t.`) que se puede
/// tocar.
Finder _button(String Function() label) => find
    .byWidgetPredicate(
      (widget) => widget is FrButton && widget.label == label(),
    )
    .hitTestable();

/// Botón de icono de Portadora con la etiqueta accesible [label] (texto de
/// `t.`) que se puede tocar: bajo un paso quedan los anteriores.
Finder _iconButton(String Function() label) => find
    .byWidgetPredicate(
      (widget) => widget is FrIconButton && widget.semanticLabel == label(),
    )
    .hitTestable();

/// Avanza durante [length] de reloj.
Future<void> _pumpFor(WidgetTester tester, Duration length) async {
  final clock = Stopwatch()..start();
  while (clock.elapsed < length) {
    await tester.pump(_step);
  }
}

/// Avanza hasta que [finder] encuentre algo (o nada, con [gone]); falla
/// nombrando [what] si no pasa en [timeout].
Future<void> _waitFor(
  WidgetTester tester,
  Finder finder,
  String what,
  Duration timeout, {
  bool gone = false,
}) async {
  bool done() => finder.evaluate().isEmpty == gone;
  final clock = Stopwatch()..start();
  while (!done() && clock.elapsed < timeout) {
    await tester.pump(_step);
  }
  expect(done(), isTrue, reason: 'No llegó $what en ${timeout.inSeconds} s');
}

/// Guarda los `FrameTiming` que entrega el motor.
class _FrameRecorder {
  _FrameRecorder(this._binding);

  final SchedulerBinding _binding;
  final List<FrameTiming> _timings = [];

  void _onTimings(List<FrameTiming> timings) => _timings.addAll(timings);

  void start() => _binding.addTimingsCallback(_onTimings);

  void stop() => _binding.removeTimingsCallback(_onTimings);

  /// Número del último frame empezado; el motor numera igual sus
  /// `FrameTiming`.
  int get lastFrame => _binding.platformDispatcher.frameData.frameNumber;

  int get _lastReported =>
      _timings.fold(-1, (last, timing) => math.max(last, timing.frameNumber));

  /// Espera a tener los `FrameTiming` hasta el último frame empezado.
  Future<void> flush(WidgetTester tester) async {
    final last = lastFrame;
    final clock = Stopwatch()..start();
    while (_lastReported < last && clock.elapsed < _flushTimeout) {
      await tester.pump(_step);
    }
  }

  /// Los `FrameTiming` de los frames con número en (after, upTo].
  List<FrameTiming> between(int after, int upTo) => [
    for (final timing in _timings)
      if (timing.frameNumber > after && timing.frameNumber <= upTo) timing,
  ];
}

/// Escena `name` con los frames de número en (`after`, `upTo`].
typedef _Window = ({String name, int after, int upTo});

/// Corre las escenas y anota qué frames tiene cada una.
class _Scenes {
  _Scenes(this._tester, this._recorder);

  final WidgetTester _tester;
  final _FrameRecorder _recorder;
  final List<_Window> windows = [];

  /// Escena [name] de [length] de reloj que empieza con [action].
  Future<void> run(
    String name,
    Duration length, [
    Future<void> Function()? action,
  ]) async {
    final after = _recorder.lastFrame;
    final clock = Stopwatch()..start();
    await action?.call();
    await _pumpFor(_tester, length - clock.elapsed);
    windows.add((name: name, after: after, upTo: _recorder.lastFrame));
  }

  /// Escena [name] que empieza tocando [target] ([what]) en cuanto aparece;
  /// la espera queda fuera de la escena.
  Future<void> tap(
    String name,
    Finder target,
    String what,
    Duration length,
  ) async {
    await _waitFor(_tester, target, '$what (escena $name)', _findTimeout);
    await run(name, length, () => _tester.tap(target.first));
  }
}

/// Resumen de los frames de una escena.
class _Summary {
  const _Summary({
    required this.frames,
    required this.build,
    required this.raster,
    required this.over8,
    required this.over16,
    required this.buildOver16,
    required this.rasterOver16,
  });

  factory _Summary.of(List<FrameTiming> timings) {
    double ms(Duration duration) => duration.inMicroseconds / 1000;
    double percent(bool Function(FrameTiming) test) =>
        timings.isEmpty ? 0 : 100 * timings.where(test).length / timings.length;
    bool over(FrameTiming timing, double limit) =>
        ms(timing.buildDuration) > limit || ms(timing.rasterDuration) > limit;
    return _Summary(
      frames: timings.length,
      build: _Percentiles.of([
        for (final timing in timings) ms(timing.buildDuration),
      ]),
      raster: _Percentiles.of([
        for (final timing in timings) ms(timing.rasterDuration),
      ]),
      over8: percent((timing) => over(timing, 8)),
      over16: percent((timing) => over(timing, 16)),
      buildOver16: percent((timing) => ms(timing.buildDuration) > 16),
      rasterOver16: percent((timing) => ms(timing.rasterDuration) > 16),
    );
  }

  final int frames;
  final _Percentiles build;
  final _Percentiles raster;

  /// % de frames con build o raster por encima de 8 ms.
  final double over8;

  /// % de frames con build o raster por encima de 16 ms.
  final double over16;
  final double buildOver16;
  final double rasterOver16;

  Map<String, dynamic> toJson() => {
    'frames': frames,
    'build_ms': build.toJson(),
    'raster_ms': raster.toJson(),
    'over_8ms_pct': _round(over8),
    'over_16ms_pct': _round(over16),
    'build_over_16ms_pct': _round(buildOver16),
    'raster_over_16ms_pct': _round(rasterOver16),
  };
}

/// p50, p90, p99 y máximo en ms, por rango más cercano.
class _Percentiles {
  const _Percentiles(this.p50, this.p90, this.p99, this.max);

  factory _Percentiles.of(List<double> values) {
    final sorted = [...values]..sort();
    double at(double percent) {
      if (sorted.isEmpty) return 0;
      final rank = (percent / 100 * sorted.length).ceil() - 1;
      return sorted[rank.clamp(0, sorted.length - 1)];
    }

    return _Percentiles(at(50), at(90), at(99), at(100));
  }

  final double p50;
  final double p90;
  final double p99;
  final double max;

  Map<String, dynamic> toJson() => {
    'p50': _round(p50),
    'p90': _round(p90),
    'p99': _round(p99),
    'max': _round(max),
  };
}

/// Resultado de la prueba: lo que el driver escribe en
/// `build/perf_frames.json`.
class _Report {
  const _Report({
    required this.mode,
    required this.platform,
    required this.refreshRate,
    required this.scenes,
  });

  final String mode;
  final String platform;
  final double refreshRate;
  final Map<String, _Summary> scenes;

  Map<String, dynamic> toJson() => {
    'mode': mode,
    'platform': platform,
    'refresh_hz': _round(refreshRate),
    'scenes': {
      for (final MapEntry(key: name, value: summary) in scenes.entries)
        name: summary.toJson(),
    },
  };

  /// La misma tabla, legible en la consola.
  String table() {
    String number(double value) => value.toStringAsFixed(1).padLeft(5);
    String triple(_Percentiles p) =>
        '${number(p.p50)} /${number(p.p90)} /${number(p.p99)}';
    String percent(double value) => '${value.toStringAsFixed(1)} %'.padLeft(7);
    String row(List<String> cells) => [
      cells[0].padRight(18),
      cells[1].padLeft(6),
      cells[2].padRight(21),
      cells[3].padRight(21),
      cells[4].padLeft(7),
      cells[5].padLeft(7),
    ].join('  ');
    final table = StringBuffer()
      ..writeln('perf_test · $mode · $platform · ${refreshRate.round()} Hz');
    if (mode != 'profile') {
      table.writeln(
        'Ojo: en $mode los tiempos no son los del teléfono; mide con '
        '--profile en un teléfono real.',
      );
    }
    table.write(
      row([
        'escena',
        'frames',
        'build p50/p90/p99 ms',
        'raster p50/p90/p99 ms',
        '>8 ms',
        '>16 ms',
      ]),
    );
    for (final MapEntry(key: name, value: summary) in scenes.entries) {
      table
        ..writeln()
        ..write(
          row([
            name,
            '${summary.frames}',
            triple(summary.build),
            triple(summary.raster),
            percent(summary.over8),
            percent(summary.over16),
          ]),
        );
    }
    return table.toString();
  }
}

/// Redondea a centésimas para el JSON.
double _round(double value) => (value * 100).roundToDouble() / 100;
