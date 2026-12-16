import 'dart:async';

/// Destino de los informes de fallos: Crashlytics en la app, uno falso en
/// las pruebas.
abstract interface class CrashSink {
  /// Enciende o apaga la recolección de informes.
  Future<void> setCollectionEnabled({required bool enabled});

  /// Anota un paso en el rastro que acompaña al próximo informe.
  Future<void> log(String message);

  /// Envía un error con su pila.
  Future<void> recordError(
    Object error,
    StackTrace? stack, {
    required bool fatal,
  });
}

/// Error que de verdad se envía: el tipo del original y su mensaje sin datos
/// personales (ver [sanitizeCrashMessage]).
final class CrashReport implements Exception {
  /// Crea un informe con el [type] del error original y su [message] limpio.
  const CrashReport(this.type, this.message);

  /// Construye el informe de [error], con el mensaje ya limpio.
  factory CrashReport.of(Object error) {
    final type = error.runtimeType.toString();
    var message = error.toString();
    if (message.startsWith('$type: ')) {
      message = message.substring(type.length + 2);
    }
    return CrashReport(type, sanitizeCrashMessage(message));
  }

  /// Tipo del error original.
  final String type;

  /// Mensaje del error original, sin datos personales.
  final String message;

  @override
  String toString() => '$type: $message';
}

/// Informa los errores no atrapados, sin datos personales, solo si se pudo
/// conectar con el servicio de fallos y la recolección está encendida.
final class CrashReporter {
  const CrashReporter._(this._sink);

  /// Reportero que no envía nada: sin configuración, en debug o en pruebas.
  static const disabled = CrashReporter._(null);

  final CrashSink? _sink;

  /// Conecta con el servicio de fallos mediante [connect] y fija la
  /// recolección en [collect] (en la app, solo en release).
  ///
  /// Si [connect] devuelve `null` o lanza (no hay configuración de Firebase),
  /// devuelve [disabled] sin lanzar.
  static Future<CrashReporter> start({
    required Future<CrashSink?> Function() connect,
    required bool collect,
  }) async {
    try {
      final sink = await connect();
      if (sink == null) return disabled;
      await sink.setCollectionEnabled(enabled: collect);
      return collect ? CrashReporter._(sink) : disabled;
    } on Object {
      return disabled;
    }
  }

  /// Si envía informes.
  bool get isEnabled => _sink != null;

  /// Informa [error] como fatal, con su [stack] y el mensaje limpio. No lanza
  /// aunque el envío falle.
  void report(Object error, StackTrace? stack) {
    final sink = _sink;
    if (sink == null) return;
    unawaited(_send(sink, error, stack));
  }

  /// Anota [step] (limpio) en el rastro que acompaña al próximo informe.
  /// No lanza.
  void log(String step) {
    final sink = _sink;
    if (sink == null) return;
    unawaited(_quietly(() => sink.log(sanitizeCrashMessage(step))));
  }

  /// Informa [issue] como no fatal: algo salió mal sin cerrar la app. Lleva
  /// el rastro anotado con [log]. No lanza.
  void reportIssue(String issue) {
    final sink = _sink;
    if (sink == null) return;
    final report = CrashReport(issueType, sanitizeCrashMessage(issue));
    final stack = StackTrace.current;
    unawaited(_quietly(() => sink.recordError(report, stack, fatal: false)));
  }

  /// Tipo con que llegan los avisos de [reportIssue].
  static const issueType = 'FrecuIssue';

  static Future<void> _send(CrashSink sink, Object error, StackTrace? stack) =>
      _quietly(
        () => sink.recordError(CrashReport.of(error), stack, fatal: true),
      );

  static Future<void> _quietly(Future<void> Function() action) async {
    try {
      await action();
    } on Object {
      // Sin red o sin servicio: el fallo ya quedó en AppLogger.
    }
  }
}

/// Largo máximo del mensaje de un informe.
const crashMessageMaxLength = 500;

final _patterns = <(RegExp, String)>[
  (RegExp(r'[a-zA-Z][a-zA-Z0-9+.-]*://\S+'), '<url>'),
  (RegExp(r'[\w.+-]+@[\w-]+(?:\.[\w-]+)+'), '<email>'),
  (
    RegExp(
      '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-'
      '[0-9a-fA-F]{12}',
    ),
    '<id>',
  ),
  (
    RegExp(r'(?<![\w.:])[0-9a-fA-F]{0,4}(?::[0-9a-fA-F]{0,4}){2,7}(?:%\w+)?'),
    '<ip>',
  ),
  (RegExp(r'\b\d{1,3}(?:\.\d{1,3}){3}(?::\d+)?\b'), '<ip>'),
  (RegExp("'[^']*'"), '<text>'),
  (RegExp('"[^"]*"'), '<text>'),
  (RegExp(r'\b(?=[0-9a-fA-F]*\d)[0-9a-fA-F]{8,}\b'), '<id>'),
  (RegExp(r'\d{4,}'), '<n>'),
];

/// Quita de [message] lo que puede ser personal: URL, correos, UUID, IP,
/// texto entre comillas (nombres), ids en hexadecimal y números de 4 o más
/// cifras (códigos de acceso, puertos), y lo recorta a
/// [crashMessageMaxLength] caracteres.
String sanitizeCrashMessage(String message) {
  var clean = message;
  for (final (pattern, replacement) in _patterns) {
    clean = clean.replaceAll(pattern, replacement);
  }
  return clean.length > crashMessageMaxLength
      ? clean.substring(0, crashMessageMaxLength)
      : clean;
}
