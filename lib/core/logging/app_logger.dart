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
