import 'package:frecu/core/logging/crash_reporter.dart';
import 'package:frecu/core/logging/diagnostic_log.dart';
import 'package:logger/logger.dart';

/// Wrapper centralizado para emisión de logs estructurados en toda la app.
abstract final class AppLogger {
  static final Logger _logger = Logger(
    printer: PrettyPrinter(methodCount: 0, lineLength: 80),
  );

  /// Nivel debug.
  static void d(String message, [Object? error, StackTrace? stackTrace]) {
    _logger.d(message, error: error, stackTrace: stackTrace);
    _toFile('D', message, error);
  }

  /// Nivel informativo.
  static void i(String message, [Object? error, StackTrace? stackTrace]) {
    _logger.i(message, error: error, stackTrace: stackTrace);
    _toFile('I', message, error);
  }

  /// Nivel advertencia.
  static void w(String message, [Object? error, StackTrace? stackTrace]) {
    _logger.w(message, error: error, stackTrace: stackTrace);
    _toFile('W', message, error);
  }

  /// Nivel error.
  static void e(String message, [Object? error, StackTrace? stackTrace]) {
    _logger.e(message, error: error, stackTrace: stackTrace);
    _toFile('E', message, error);
  }

  static CrashReporter _crashes = CrashReporter.disabled;

  /// Reportero de [step] e [issue] (en la app, el de Crashlytics).
  // Solo escritura: nadie más lo lee.
  // ignore: avoid_setters_without_getters
  static set crashReporter(CrashReporter reporter) => _crashes = reporter;

  /// Un paso de la conexión, como texto fijo sin datos personales (nunca
  /// nombres, códigos ni direcciones). Queda en el rastro que acompaña al
  /// próximo informe de fallos.
  static void step(String step) {
    _logger.d(step);
    _toFile('S', step, null);
    _crashes.log(step);
  }

  /// Algo salió mal sin cerrar la app: se informa como fallo no fatal con
  /// el rastro de [step]. [issue] es texto fijo, sin datos personales.
  static void issue(String issue) {
    _logger.w(issue);
    _toFile('W', issue, null);
    _crashes.reportIssue(issue);
  }

  /// Copia el mensaje, sin datos personales, al registro de diagnóstico (si
  /// está instalado).
  static void _toFile(String level, String message, Object? error) {
    if (!DiagnosticLog.isInstalled) return;
    final text = error == null
        ? message
        : '$message :: ${CrashReport.of(error)}';
    DiagnosticLog.write(level, sanitizeCrashMessage(text));
  }
}
