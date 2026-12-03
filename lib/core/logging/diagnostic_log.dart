import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Nombre del archivo de registro de diagnóstico.
const diagnosticLogFileName = 'frecu-diagnostico.log';

/// Tamaño a partir del cual el registro rota a `.1`.
const diagnosticLogMaxBytes = 5 * 1024 * 1024;

/// Cada cuánto se vacía el búfer al archivo.
const diagnosticLogFlushEvery = Duration(seconds: 2);

/// Si el registro de diagnóstico se activa: en debug y profile, nunca en
/// release ni en las pruebas ([testing]).
bool diagnosticLogEnabled({required bool releaseMode, required bool testing}) =>
    !releaseMode && !testing;

/// Si el registro se activa en esta compilación: fuera de release y fuera de
/// `flutter test` (que fija `FLUTTER_TEST`).
bool get diagnosticLogActive => diagnosticLogEnabled(
  releaseMode: kReleaseMode,
  testing: Platform.environment.containsKey('FLUTTER_TEST'),
);

/// Instala el registro en el directorio de soporte de la app, si está
/// activo y no se instaló ya. No lanza.
Future<void> installDiagnosticLog() async {
  if (!diagnosticLogActive || DiagnosticLog.isInstalled) return;
  try {
    final directory = await getApplicationSupportDirectory();
    await directory.create(recursive: true);
    DiagnosticLog.install(await DiagnosticLogFile.open(directory));
  } on Object {
    // Sin directorio: la app sigue sin registro en archivo.
  }
}

String _two(int n) => n.toString().padLeft(2, '0');

/// Línea del registro: hora local con milisegundos, [level] y [message] en
/// una sola línea.
String formatDiagnosticLine(DateTime time, String level, String message) {
  final t = time.toLocal();
  final ms = t.millisecond.toString().padLeft(3, '0');
  final stamp =
      '${t.year}-${_two(t.month)}-${_two(t.day)} '
      '${_two(t.hour)}:${_two(t.minute)}:${_two(t.second)}.$ms';
  final oneLine = message.replaceAll(RegExp(r'[\r\n]+'), ' | ');
  return '$stamp $level $oneLine\n';
}

/// Campos `clave=valor` separados por espacios, sin los nulos. Los decimales
/// van con un decimal y los valores con espacios, sin ellos.
String formatDiagnosticFields(Map<String, Object?> fields) => [
  for (final MapEntry(:key, :value) in fields.entries)
    if (value != null) '$key=${_value(value)}',
].join(' ');

String _value(Object value) => switch (value) {
  final double d when d.isFinite => d.toStringAsFixed(1),
  final bool b => b ? '1' : '0',
  _ => value.toString().replaceAll(RegExp(r'\s+'), '_'),
};

/// Archivo de registro con búfer: [log] solo guarda en memoria y el vaciado
/// (cada [flushEvery] o con [flush]) escribe con E/S asíncrona, en orden. Al
/// pasar de [maxBytes] el archivo se renombra a `.1` (reemplazando el
/// anterior) y se sigue en uno nuevo. Los fallos de E/S se ignoran.
class DiagnosticLogFile {
  /// Crea el registro sobre [file], que ya mide [initialSize] bytes.
  DiagnosticLogFile(
    this.file, {
    int initialSize = 0,
    this.maxBytes = diagnosticLogMaxBytes,
    this.flushEvery = diagnosticLogFlushEvery,
    this.clock = DateTime.now,
  }) : _size = initialSize;

  /// Abre (o crea) [diagnosticLogFileName] en [directory].
  static Future<DiagnosticLogFile> open(Directory directory) async {
    final file = File('${directory.path}/$diagnosticLogFileName');
    final size = file.existsSync() ? file.lengthSync() : 0;
    return DiagnosticLogFile(file, initialSize: size);
  }

  /// Archivo actual.
  final File file;

  /// Tamaño máximo antes de rotar.
  final int maxBytes;

  /// Cada cuánto se vacía el búfer.
  final Duration flushEvery;

  /// Reloj de las líneas (fijo en las pruebas).
  final DateTime Function() clock;
  final StringBuffer _buffer = StringBuffer();
  int _size;
  Timer? _timer;
  Future<void> _writing = Future.value();

  /// Archivo anterior, tras rotar.
  File get previous => File('${file.path}.1');

  /// Guarda una línea en el búfer; se escribe en el siguiente vaciado.
  void log(String level, String message) {
    _buffer.write(formatDiagnosticLine(clock(), level, message));
    _timer ??= Timer(flushEvery, () => unawaited(flush()));
  }

  /// Escribe lo que haya en el búfer; termina cuando está en disco.
  Future<void> flush() {
    _timer?.cancel();
    _timer = null;
    if (_buffer.isEmpty) return _writing;
    final text = _buffer.toString();
    _buffer.clear();
    return _writing = _writing.then((_) => _write(text));
  }

  Future<void> _write(String text) async {
    try {
      final bytes = utf8.encode(text);
      if (_size > 0 && _size + bytes.length > maxBytes) {
        await _ignoring(previous.delete);
        await _ignoring(() => file.rename(previous.path));
        _size = 0;
      }
      await file.writeAsBytes(bytes, mode: FileMode.append);
      _size += bytes.length;
    } on Object {
      // Sin disco o sin permiso: el registro es solo para diagnóstico.
    }
  }

  static Future<void> _ignoring(Future<Object?> Function() action) async {
    try {
      await action();
    } on Object {
      // No existía.
    }
  }

  /// Vacía y deja de programar vaciados.
  Future<void> close() => flush();
}

/// Registro de diagnóstico global de la app; no hace nada sin [install].
abstract final class DiagnosticLog {
  static DiagnosticLogFile? _file;

  /// Si hay un archivo instalado.
  static bool get isInstalled => _file != null;

  /// Escribe desde ahora en [file].
  static void install(DiagnosticLogFile file) {
    _file = file;
    write('I', 'diagnostic log started');
  }

  /// Deja de escribir (pruebas).
  static Future<void> uninstall() async {
    final file = _file;
    _file = null;
    await file?.close();
  }

  /// Escribe [message] con [level] (`D`, `I`, `W`, `E`, `S`, `V`).
  static void write(String level, String message) => _file?.log(level, message);

  /// Línea de evento: `event <name> k=v …`.
  static void event(String name, [Map<String, Object?> fields = const {}]) {
    if (_file == null) return;
    final rest = formatDiagnosticFields(fields);
    write('V', rest.isEmpty ? 'event $name' : 'event $name $rest');
  }

  /// Línea de muestra: `sample k=v …`.
  static void sample(Map<String, Object?> fields) {
    if (_file == null) return;
    write('S', 'sample ${formatDiagnosticFields(fields)}');
  }

  /// Vacía el búfer al archivo.
  static Future<void> flush() => _file?.flush() ?? Future.value();
}
