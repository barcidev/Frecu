// Filtro de viento (corte 7 de la épica de hardware V1): el canal
// `frecu/wind_filter` engancha o quita el paso alto y dice si pudo (falla
// mientras WebRTC no ha arrancado o sin la parte nativa).
// AC1: CUANDO `stats` devuelve tramos ENTONCES da `wind` (porcentaje) y, si
// hubo viento, `windAttDb`; sin tramos, con error o sin parte nativa, nada.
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
}
