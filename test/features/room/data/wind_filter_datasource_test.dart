// Filtro de viento (corte 7 de la épica de hardware V1): el canal
// `frecu/wind_filter` engancha o quita el paso alto y dice si pudo (falla
// mientras WebRTC no ha arrancado o sin la parte nativa).
// AC1: CUANDO `stats` devuelve tramos ENTONCES da `wind` (porcentaje) y, si
// hubo viento, `windAttDb`; sin tramos, con error o sin parte nativa, nada.
// AC3 (rasgos): CUANDO `stats` trae histogramas de rasgos ENTONCES da
// mediana y p90 de cada uno, `voiced` y el nivel; sin tramos, nada.
// AC2 (captura): CUANDO la parte nativa da un evento de captura ENTONCES
// sale con `state`, `rate` y `frames`; sin evento o sin parte nativa, null.
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/room/data/datasources/wind_filter_datasource.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('engancha y quita por el canal y dice si pudo', () async {
    final calls = <(String, Object?)>[];
    final filter = WindFilterDataSource(
      invoke: (method, enabled) async {
        calls.add((method, enabled));
        return true;
      },
    );

    expect(await filter.setEnabled(enabled: true), isTrue);
    expect(await filter.setEnabled(enabled: false), isTrue);
    expect(calls, [('setEnabled', true), ('setEnabled', false)]);
  });

  test('si WebRTC aún no arrancó, no queda enganchado', () async {
    final filter = WindFilterDataSource(invoke: (_, _) async => false);

    expect(await filter.setEnabled(enabled: true), isFalse);
  });

  test('sin la parte nativa no queda enganchado ni lanza', () async {
    expect(await WindFilterDataSource().setEnabled(enabled: true), isFalse);
  });

  test('AC1: stats da el porcentaje de viento y cuánto bajó', () async {
    final filter = WindFilterDataSource(
      invoke: (method, _) async => method == 'stats'
          ? {
              'frames': 200,
              'windFrames': 50,
              'inEnergy': 1000.0,
              'outEnergy': 10.0,
            }
          : null,
    );

    expect(await filter.stats(), {'wind': 25, 'windAttDb': 20.0});
  });

  test('AC1: sin viento solo da wind=0', () async {
    final filter = WindFilterDataSource(
      invoke: (_, _) async => {
        'frames': 200,
        'windFrames': 0,
        'inEnergy': 0.0,
        'outEnergy': 0.0,
      },
    );

    expect(await filter.stats(), {'wind': 0});
  });

  test('AC1: sin tramos, con error o sin parte nativa no da campos', () async {
    final off = WindFilterDataSource(
      invoke: (_, _) async => {
        'frames': 0,
        'windFrames': 0,
        'inEnergy': 0.0,
        'outEnergy': 0.0,
      },
    );
    final failing = WindFilterDataSource(
      invoke: (_, _) async => throw Exception('canal'),
    );

    expect(await off.stats(), isEmpty);
    expect(await failing.stats(), isEmpty);
    expect(await WindFilterDataSource().stats(), isEmpty);
  });

  test('AC3: la mediana y el p90 salen del histograma', () {
    expect(histogramPercentile([0, 5, 0, 5], 0.5), 1);
    expect(histogramPercentile([0, 5, 0, 5], 0.9), 3);
    expect(histogramPercentile([0, 0, 1], 0.5), 2);
    expect(histogramPercentile([0, 0, 0], 0.5), isNull);
  });

  test('AC3: stats da los rasgos de los tramos de la ventana', () async {
    List<int> hist(Map<int, int> counts, [int size = 101]) => [
      for (var i = 0; i < size; i++) counts[i] ?? 0,
    ];
    final filter = WindFilterDataSource(
      invoke: (_, _) async => {
        'frames': 100,
        'windFrames': 0,
        'inEnergy': 0.0,
        'outEnergy': 0.0,
        'featureFrames': 100,
        'voicedFrames': 25,
        'lowHist': hist({40: 60, 80: 40}),
        'pitchHist': hist({10: 50, 70: 50}),
        'highHist': hist({5: 80, 60: 20}),
        'zcrHist': hist({2: 80, 30: 20}),
        'levelHist': hist({60: 70, 100: 30}, 121),
        'levelMinDb': -120.0,
        'levelMax': -18.26,
      },
    );

    expect(await filter.stats(), {
      'wind': 0,
      'lowMed': 40,
      'lowP90': 80,
      'pitchMed': 10,
      'pitchP90': 70,
      'voiced': 25,
      'inDbMed': -60,
      'inDbMax': -18.3,
      'hfMed': 5,
      'hfP90': 60,
      'zcrMed': 2,
      'zcrP90': 30,
    });
  });

  test('AC3: sin tramos de rasgos no da sus campos', () {
    expect(WindFilterDataSource.featureFields({'featureFrames': 0}), isEmpty);
    expect(WindFilterDataSource.featureFields(const {}), isEmpty);
  });

  test(
    'AC2: los eventos de la captura salen con estado, frecuencia y largo',
    () async {
      final events = [
        {'state': 'start', 'rate': 48000, 'frames': 2880000},
        {'state': 'done', 'rate': 48000, 'frames': 2880000},
      ];
      final filter = WindFilterDataSource(
        invoke: (method, _) async =>
            method == 'captureEvent' && events.isNotEmpty
            ? events.removeAt(0)
            : null,
      );

      expect(await filter.captureEvent(), {
        'state': 'start',
        'rate': 48000,
        'frames': 2880000,
      });
      expect((await filter.captureEvent())?['state'], 'done');
      expect(await filter.captureEvent(), isNull);
    },
  );

  test('AC2: sin parte nativa o con error no hay evento de captura', () async {
    final failing = WindFilterDataSource(
      invoke: (_, _) async => throw Exception('canal'),
    );

    expect(await failing.captureEvent(), isNull);
    expect(await WindFilterDataSource().captureEvent(), isNull);
  });
}
