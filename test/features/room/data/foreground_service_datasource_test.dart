import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/room/data/datasources/foreground_service_datasource.dart';

const _texts = ForegroundNotificationTexts(
  channelName: 'Frecu en segundo plano',
  channelDescription: 'Mantiene la conexión',
  title: 'Frecu activa',
  connected: 'Conectado',
  reconnecting: 'Reconectando…',
  leave: 'Salir de la frecu',
);

RoomNotificationContent _card(String subtitle) => RoomNotificationContent(
  title: 'Ruta 40',
  subtitle: subtitle,
  note: 'Sol4',
  accent: 0xFFC4E05C,
  art: Uint8List.fromList([1, 2]),
  buttons: const [
    RoomNotificationButton(
      RoomNotificationAction.mic,
      RoomNotificationIcon.mic,
      'Hablar',
    ),
  ],
);

void main() {
  group('ForegroundServiceDataSource', () {
    late List<(String, Object?)> calls;
    late ForegroundServiceDataSource service;

    setUp(() {
      calls = [];
      service = ForegroundServiceDataSource(
        texts: () => _texts,
        invoke: (method, args) async {
          calls.add((method, args));
          return null;
        },
      );
    });

    Map<String, Object?> args(int i) => calls[i].$2! as Map<String, Object?>;

    test('arranca con el canal y el contenido de arranque, y para', () async {
      await service.startService(
        roomName: 'Ruta 40',
        status: ForegroundStatus.connected,
      );
      expect(service.isRunning, isTrue);
      expect(calls.single.$1, 'start');
      expect(args(0)['channelName'], 'Frecu en segundo plano');
      expect(args(0)['location'], isFalse);
      final content = args(0)['content']! as Map<String, Object?>;
      expect(content['title'], 'Ruta 40');
      expect(content['subtitle'], 'Conectado');

      await service.updateNotification(
        roomName: 'Ruta 40',
        status: ForegroundStatus.reconnecting,
      );
      expect(calls.last.$1, 'update');
      expect(args(1)['subtitle'], 'Reconectando…');
      expect(args(1)['accent'], 0xFFFFB547);

      await service.stopService();
      expect(service.isRunning, isFalse);
      expect(calls.last.$1, 'stop');
    });

    test('el contenido de la app manda sobre el de arranque, y no pasa a la '
        'frecu siguiente', () async {
      // Fuera de la frecu no se guarda.
      await service.show(_card('Fuera'));
      expect(calls, isEmpty);

      await service.startService(
        roomName: 'Ruta 40',
        status: ForegroundStatus.connected,
      );
      await service.show(_card('Ana · hablando'));
      expect(calls.last.$1, 'update');
      expect(args(1)['subtitle'], 'Ana · hablando');
      expect(args(1)['note'], 'Sol4');
      expect(args(1)['art'], [1, 2]);
      expect(args(1)['buttons'], [
        {'id': 'mic', 'icon': 'mic', 'label': 'Hablar'},
      ]);

      // Reconectar o volver a unirse no pisa lo que mandó la app.
      await service.updateNotification(
        roomName: 'Ruta 40',
        status: ForegroundStatus.reconnecting,
      );
      await service.startService(
        roomName: 'Ruta 40',
        status: ForegroundStatus.connected,
      );
      expect(calls.length, 2);

      await service.stopService();
      await service.startService(
        roomName: 'Ruta 41',
        status: ForegroundStatus.connected,
      );
      final next = args(3)['content']! as Map<String, Object?>;
      expect(next['title'], 'Ruta 41');
      expect(next['subtitle'], 'Conectado');
    });

    test('la ubicación suma su tipo al servicio solo cuando cambia', () async {
      await service.setLocationActive(active: true);
      expect(calls, isEmpty);
      await service.startService(
        roomName: 'Ruta 40',
        status: ForegroundStatus.connected,
      );
      expect(args(0)['location'], isTrue);
      await service.setLocationActive(active: true);
      await service.setLocationActive(active: false);
      expect(calls.last, ('setLocation', false));
      expect(calls.length, 2);
    });

    test('AC3: parar el servicio quita la ubicación: la frecu siguiente '
        'arranca sin el tipo location', () async {
      await service.startService(
        roomName: 'Ruta 40',
        status: ForegroundStatus.connected,
      );
      await service.setLocationActive(active: true);
      await service.stopService();
      expect(service.locationActive, isFalse);

      await service.startService(
        roomName: 'Ruta 41',
        status: ForegroundStatus.connected,
      );
      expect(calls.last.$1, 'start');
      expect(args(calls.length - 1)['location'], isFalse);
    });

    test('sin servicio nativo (pruebas, iOS) no llama a nadie', () async {
      final quiet = ForegroundServiceDataSource();
      expect(quiet.isAvailable, isFalse);
      await quiet.init();
      await quiet.startService(
        roomName: 'Ruta 40',
        status: ForegroundStatus.connected,
      );
      expect(quiet.isRunning, isTrue);
      await quiet.stopService();
      expect(quiet.isRunning, isFalse);
      await quiet.dispose();
    });
  });

  group('ForegroundServiceDataSource cuando Android no lo deja arrancar', () {
    late List<(String, Object?)> calls;
    late List<Map<String, Object?>> events;
    late Object? startResult;
    late Completer<Object?>? pendingStart;
    late ForegroundServiceDataSource service;

    setUp(() {
      calls = [];
      events = [];
      startResult = true;
      pendingStart = null;
      service = ForegroundServiceDataSource(
        texts: () => _texts,
        logEvent: events.add,
        invoke: (method, args) async {
          calls.add((method, args));
          if (method != 'start') return null;
          final pending = pendingStart;
          if (pending != null) return pending.future;
          return startResult;
        },
      );
    });

    Future<void> join() => service.startService(
      roomName: 'Ruta 40',
      status: ForegroundStatus.connected,
    );

    test('AC1: start en false no queda corriendo', () async {
      startResult = false;
      await join();
      expect(service.isRunning, isFalse);
      expect(events, [
        {'state': 'refused', 'reason': 'start'},
      ]);
      // Sin servicio, los cambios no van a lo nativo.
      await service.updateNotification(
        roomName: 'Ruta 40',
        status: ForegroundStatus.reconnecting,
      );
      await service.show(_card('Ana · hablando'));
      expect(calls.map((c) => c.$1), ['start']);
    });

    test('AC2: el aviso nativo de que paró lo deja sin correr', () async {
      await join();
      expect(service.isRunning, isTrue);
      expect(events.single, {'state': 'started', 'reason': 'welcome'});

      service.handleStopped('promote');
      expect(service.isRunning, isFalse);
      expect(events.last, {'state': 'refused', 'reason': 'promote'});
      // Un segundo aviso no repite el evento.
      service.handleStopped('destroyed');
      expect(events.length, 2);
    });

    test('AC2: un aviso mientras start espera cuenta como rechazo', () async {
      pendingStart = Completer<Object?>();
      final starting = join();
      await Future<void>.delayed(Duration.zero);
      service.handleStopped('promote');
      pendingStart!.complete(true);
      await starting;
      expect(service.isRunning, isFalse);
      expect(events.single, {'state': 'refused', 'reason': 'promote'});
    });

    test('AC3, AC4: reintenta una vez al volver al frente con la tarjeta '
        'más reciente', () async {
      startResult = false;
      await join();
      await service.show(_card('Ana · hablando'));

      startResult = true;
      await service.onResumed();
      expect(service.isRunning, isTrue);
      expect(calls.where((c) => c.$1 == 'start'), hasLength(2));
      final content =
          (calls.last.$2! as Map<String, Object?>)['content']!
              as Map<String, Object?>;
      expect(content['subtitle'], 'Ana · hablando');
      expect(events, [
        {'state': 'refused', 'reason': 'start'},
        {'state': 'retry', 'reason': 'resumed'},
        {'state': 'started', 'reason': 'resumed'},
      ]);

      // Ya corre: volver al frente no hace nada.
      await service.onResumed();
      expect(calls.where((c) => c.$1 == 'start'), hasLength(2));
    });

    test('AC3: sin frecu activa no reintenta', () async {
      await service.onResumed();
      startResult = false;
      await join();
      await service.stopService();
      await service.onResumed();
      expect(calls.where((c) => c.$1 == 'start'), hasLength(1));
      expect(events.where((e) => e['state'] == 'retry'), isEmpty);
    });

    test('AC3: tras el aviso nativo reintenta al volver al frente', () async {
      await join();
      service.handleStopped('promote');
      await service.onResumed();
      expect(service.isRunning, isTrue);
      expect(calls.where((c) => c.$1 == 'start'), hasLength(2));
    });

    test('AC5: salir mientras start espera no deja el servicio corriendo, '
        'y la frecu siguiente arranca de cero', () async {
      pendingStart = Completer<Object?>();
      final starting = join();
      await Future<void>.delayed(Duration.zero);
      await service.stopService();
      pendingStart!.complete(true);
      await starting;
      expect(service.isRunning, isFalse);

      pendingStart = null;
      await service.startService(
        roomName: 'Ruta 41',
        status: ForegroundStatus.connected,
      );
      expect(service.isRunning, isTrue);
      expect(calls.map((c) => c.$1), ['start', 'stop', 'start']);
      final content =
          (calls.last.$2! as Map<String, Object?>)['content']!
              as Map<String, Object?>;
      expect(content['title'], 'Ruta 41');
    });

    test('AC4: envía lockScreenControls en start y update al cambiar la '
        'preferencia', () async {
      Map<String, Object?> payload(int index) =>
          calls[index].$2! as Map<String, Object?>;

      await service.startService(
        roomName: 'Ruta 42',
        status: ForegroundStatus.connected,
      );
      expect(payload(0)['lockScreenControls'], isTrue);

      await service.setLockScreenControls(enabled: false);
      expect(calls.last.$1, 'update');
      expect(payload(calls.length - 1)['lockScreenControls'], isFalse);

      await service.updateNotification(
        roomName: 'Ruta 42',
        status: ForegroundStatus.reconnecting,
      );
      expect(payload(calls.length - 1)['lockScreenControls'], isFalse);

      await service.stopService();
      await service.startService(
        roomName: 'Ruta 43',
        status: ForegroundStatus.connected,
      );
      expect(payload(calls.length - 1)['lockScreenControls'], isFalse);
    });
  });
}
