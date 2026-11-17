// AC1: CUANDO la app corre en debug o profile ENTONCES AppLogger escribe cada mensaje, con hora local y milisegundos y sin datos personales, en el archivo; en release (o en pruebas) no se activa.
// AC2: CUANDO el archivo supera ~5 MB ENTONCES se renombra a .1 y se sigue en uno nuevo.
// AC3: CUANDO se escribe una línea ENTONCES va a un búfer que se vacía con E/S asíncrona.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/core/logging/app_logger.dart';
import 'package:frecu/core/logging/diagnostic_log.dart';

void main() {
  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('frecu_diag_');
  });

  tearDown(() async {
    await DiagnosticLog.uninstall();
    dir.deleteSync(recursive: true);
  });

  final at = DateTime(2026, 11, 17, 9, 5, 7, 42);

  test('AC1: la línea lleva hora local con milisegundos y una sola línea', () {
    expect(
      formatDiagnosticLine(at, 'I', 'uno\ndos'),
      '2026-11-17 09:05:07.042 I uno | dos\n',
    );
  });

  test('AC1: los campos van como clave=valor, sin nulos', () {
    expect(
      formatDiagnosticFields({
        'st': 'connected',
        'n': 3,
        'rtt': 12.345,
        'host': true,
        'x': null,
        'r': 'a b',
      }),
      'st=connected n=3 rtt=12.3 host=1 r=a_b',
    );
  });

  test('AC1: en release o en pruebas no se activa; en debug/profile sí', () {
    expect(diagnosticLogEnabled(releaseMode: true, testing: false), isFalse);
    expect(diagnosticLogEnabled(releaseMode: false, testing: true), isFalse);
    expect(diagnosticLogEnabled(releaseMode: false, testing: false), isTrue);
    // En `flutter test` nunca se instala solo.
    expect(diagnosticLogActive, isFalse);
  });

  test('AC1: AppLogger escribe en el archivo sin IPs ni nombres', () async {
    final file = DiagnosticLogFile(
      File('${dir.path}/$diagnosticLogFileName'),
      clock: () => at,
    );
    DiagnosticLog.install(file);
    AppLogger.w("Error joining room at 192.168.1.20:47800 as 'Ana'");
    await DiagnosticLog.flush();
    final text = file.file.readAsStringSync();
    expect(text, contains('2026-11-17 09:05:07.042 W Error joining room at'));
    expect(text, isNot(contains('192.168')));
    expect(text, isNot(contains('Ana')));
  });

  test('AC3: lo escrito queda en el búfer hasta vaciar', () async {
    final file = DiagnosticLogFile(
      File('${dir.path}/$diagnosticLogFileName'),
      clock: () => at,
    )..log('S', 'sample n=1');
    expect(file.file.existsSync(), isFalse);
    await file.flush();
    expect(file.file.readAsStringSync(), endsWith('S sample n=1\n'));
  });

  test('AC2: al pasar del tope rota a .1 y sigue en uno nuevo', () async {
    final file = DiagnosticLogFile(
      File('${dir.path}/$diagnosticLogFileName'),
      maxBytes: 100,
      clock: () => at,
    );
    for (var i = 0; i < 3; i++) {
      file.log('I', 'a' * 40);
      await file.flush();
    }
    expect(file.previous.existsSync(), isTrue);
    expect(file.previous.lengthSync(), lessThanOrEqualTo(100));
    expect(
      file.file.readAsStringSync().split('\n').where((l) => l.isNotEmpty),
      hasLength(1),
    );
    // Rotar otra vez reemplaza el .1 anterior.
    for (var i = 0; i < 2; i++) {
      file.log('I', 'b' * 40);
      await file.flush();
    }
    expect(file.previous.readAsStringSync(), contains('b'));
  });

  test('AC2: abrir sigue el tamaño del archivo que ya había', () async {
    File('${dir.path}/$diagnosticLogFileName').writeAsStringSync('x' * 10);
    final file = await DiagnosticLogFile.open(dir);
    file.log('I', 'hola');
    await file.flush();
    expect(file.file.readAsStringSync(), startsWith('x' * 10));
  });
}
