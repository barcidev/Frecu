// AC3: CUANDO la persona concede el permiso ENTONCES la app pide a lo nativo volver a publicar la tarjeta (`refresh` por `frecu/room_service`) si el servicio corre; CUANDO lo niega ENTONCES la frecu sigue activa y no se vuelve a publicar nada.
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/room/data/datasources/foreground_service_datasource.dart';

void main() {
  group('ForegroundServiceDataSource.refreshCard', () {
    late List<String> calls;
    late Object? startAnswer;
    late ForegroundServiceDataSource service;

    setUp(() {
      calls = [];
      startAnswer = null;
      service = ForegroundServiceDataSource(
        invoke: (method, _) async {
          calls.add(method);
          return method == 'start' ? startAnswer : null;
        },
      );
    });

    Future<void> start() => service.startService(
      roomName: 'Ruta 40',
      status: ForegroundStatus.connected,
    );

    test('AC3: con el servicio en primer plano, pide a lo nativo volver a '
        'publicar la tarjeta', () async {
      await start();
      calls.clear();

      await service.refreshCard();

      expect(calls, ['refresh']);
    });

    test('AC3: sin servicio en primer plano no manda nada', () async {
      await service.refreshCard();
      expect(calls, isEmpty);

      // Android no lo dejó pasar a primer plano.
      startAnswer = false;
      await start();
      calls.clear();
      await service.refreshCard();
      expect(calls, isEmpty);

      // Ya se salió de la frecu.
      startAnswer = null;
      await service.onResumed();
      await service.stopService();
      calls.clear();
      await service.refreshCard();
      expect(calls, isEmpty);
    });
  });
}
