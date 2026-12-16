// AC2: CUANDO la conexión con Firebase falla o no hay configuración ENTONCES `CrashReporter` queda desactivado y `report` no envía nada ni lanza.
// AC3: CUANDO Firebase arranca y la app corre en release ENTONCES los errores no atrapados se informan como fatales con su pila y un mensaje sin datos personales; en debug la recolección queda apagada y no se informa nada.
// AC4: CUANDO el mensaje de un error contiene un nombre entre comillas, un código de acceso, un id de sala, una IP, una URL, un correo o un UUID ENTONCES el informe no lo contiene y conserva el tipo del error.
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/core/logging/crash_reporter.dart';

final class _FakeSink implements CrashSink {
  final collection = <bool>[];
  final records = <(Object, StackTrace?, bool)>[];
  final logs = <String>[];

  @override
  Future<void> log(String message) async => logs.add(message);

  @override
  Future<void> setCollectionEnabled({required bool enabled}) async {
    collection.add(enabled);
  }

  @override
  Future<void> recordError(
    Object error,
    StackTrace? stack, {
    required bool fatal,
  }) async {
    records.add((error, stack, fatal));
  }
}

final class _ThrowingSink implements CrashSink {
  @override
  Future<void> log(String message) async {}

  @override
  Future<void> setCollectionEnabled({required bool enabled}) async {}

  @override
  Future<void> recordError(
    Object error,
    StackTrace? stack, {
    required bool fatal,
  }) => Future.error(StateError('sin red'));
}

final class _RoomError implements Exception {
  const _RoomError(this.message);

  final String message;

  @override
  String toString() => '_RoomError: $message';
}

void main() {
  group('CrashReporter.start', () {
    test('AC2: sin configuración (connect devuelve null) queda desactivado '
        'y report no lanza', () async {
      final reporter = await CrashReporter.start(
        connect: () async => null,
        collect: true,
      );

      expect(reporter.isEnabled, isFalse);
      expect(
        () => reporter.report(StateError('x'), StackTrace.current),
        returnsNormally,
      );
    });

    test('AC2: si la conexión con Firebase lanza queda desactivado', () async {
      final reporter = await CrashReporter.start(
        connect: () => Future.error(Exception('no-app')),
        collect: true,
      );

      expect(reporter.isEnabled, isFalse);
      expect(
        () => reporter.report(StateError('x'), StackTrace.current),
        returnsNormally,
      );
    });

    test('AC2: el reportero desactivado no envía nada', () {
      expect(CrashReporter.disabled.isEnabled, isFalse);
      expect(
        () => CrashReporter.disabled.report(StateError('x'), null),
        returnsNormally,
      );
    });

    test('AC3: en release enciende la recolección e informa como fatal con '
        'su pila', () async {
      final sink = _FakeSink();
      final reporter = await CrashReporter.start(
        connect: () async => sink,
        collect: true,
      );
      final stack = StackTrace.current;

      reporter.report(StateError('falló'), stack);
      await pumpEventQueue();

      expect(reporter.isEnabled, isTrue);
      expect(sink.collection, [true]);
      expect(sink.records, hasLength(1));
      final (error, recordedStack, fatal) = sink.records.single;
      expect(error, isA<CrashReport>());
      expect((error as CrashReport).type, 'StateError');
      expect(recordedStack, same(stack));
      expect(fatal, isTrue);
    });

    test('AC3: en debug apaga la recolección y no informa nada', () async {
      final sink = _FakeSink();
      final reporter = await CrashReporter.start(
        connect: () async => sink,
        collect: false,
      );

      reporter.report(StateError('falló'), StackTrace.current);
      await pumpEventQueue();

      expect(reporter.isEnabled, isFalse);
      expect(sink.collection, [false]);
      expect(sink.records, isEmpty);
    });

    test('AC3: si el envío falla no lanza', () async {
      final reporter = await CrashReporter.start(
        connect: () async => _ThrowingSink(),
        collect: true,
      );

      reporter.report(StateError('falló'), StackTrace.current);
      await pumpEventQueue();

      expect(reporter.isEnabled, isTrue);
    });
  });

  group('limpieza de datos personales', () {
    test('AC4: el informe no lleva nombre, código, id de sala, IP, URL, '
        'correo ni UUID y conserva el tipo', () async {
      final sink = _FakeSink();
      final reporter = await CrashReporter.start(
        connect: () async => sink,
        collect: true,
      );

      reporter.report(
        const _RoomError(
          "Jorge 'Ana María' no entró a la sala a1b2c3d4e5f6 con el código "
          '4821 desde 192.168.43.1:47800 (fe80::1c2b:3aff:fe4d:5e6f), '
          'https://join.frecu.app/r/a1b2c3d4e5f6?c=4821 '
          'ana.maria@example.com 123e4567-e89b-12d3-a456-426614174000 '
          '"Jorge"',
        ),
        StackTrace.current,
      );
      await pumpEventQueue();

      final report = sink.records.single.$1 as CrashReport;
      final text = report.toString();
      expect(report.type, '_RoomError');
      expect(text, startsWith('_RoomError'));
      for (final secret in [
        'Ana María',
        'Jorge"',
        'a1b2c3d4e5f6',
        '4821',
        '192.168.43.1',
        '47800',
        'fe80::1c2b',
        'join.frecu.app',
        'https://',
        'ana.maria@example.com',
        'example.com',
        '123e4567',
        '426614174000',
      ]) {
        expect(text, isNot(contains(secret)), reason: secret);
      }
      expect(text, contains('no entró a la sala'));
    });

    test('AC4: recorta los mensajes largos a 500 caracteres', () {
      final clean = sanitizeCrashMessage('x' * 2000);

      expect(clean.length, lessThanOrEqualTo(500));
    });

    test('AC4: deja intacto un mensaje sin datos personales', () {
      expect(
        sanitizeCrashMessage('Bad state: No element'),
        'Bad state: No element',
      );
    });
  });

  group('CrashReporter.log y reportIssue', () {
    test('anota pasos limpios y envía el aviso como no fatal', () async {
      final sink = _FakeSink();
      final reporter = await CrashReporter.start(
        connect: () async => sink,
        collect: true,
      );

      reporter
        ..log('relay: connected 192.168.1.20')
        ..reportIssue("Room without the other side 'Ana' code=4827");
      await pumpEventQueue();

      expect(sink.logs, ['relay: connected <ip>']);
      final (error, stack, fatal) = sink.records.single;
      expect(fatal, isFalse);
      expect(stack, isNotNull);
      expect(error, isA<CrashReport>());
      final report = error as CrashReport;
      expect(report.type, CrashReporter.issueType);
      expect(report.message, isNot(contains('Ana')));
      expect(report.message, isNot(contains('4827')));
    });

    test('desactivado no envía nada; un envío que falla no lanza', () async {
      expect(
        () => CrashReporter.disabled
          ..log('x')
          ..reportIssue('y'),
        returnsNormally,
      );
      final failing = await CrashReporter.start(
        connect: () async => _ThrowingSink(),
        collect: true,
      );
      failing.reportIssue('y');
      await pumpEventQueue();
    });
  });
}
