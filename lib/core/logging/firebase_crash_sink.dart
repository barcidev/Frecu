import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:frecu/core/logging/app_logger.dart';
import 'package:frecu/core/logging/crash_reporter.dart';

/// Inicializa Firebase con la configuración nativa (`google-services.json` en
/// Android, `GoogleService-Info.plist` en iOS) y devuelve el sumidero de
/// Crashlytics, o `null` si no hay configuración o Firebase no arranca.
Future<CrashSink?> connectFirebaseCrashlytics() async {
  try {
    await Firebase.initializeApp();
    return FirebaseCrashSink(FirebaseCrashlytics.instance);
  } on Object catch (e) {
    AppLogger.i('Crashlytics desactivado: sin configuración de Firebase', e);
    return null;
  }
}

/// [CrashSink] sobre Firebase Crashlytics. No adjunta claves ni identificador
/// de usuario: solo el error ya limpio, su pila y el rastro de pasos fijos de
/// la conexión ([CrashReporter.log]).
final class FirebaseCrashSink implements CrashSink {
  /// Crea el sumidero sobre la instancia de Crashlytics.
  const FirebaseCrashSink(this._crashlytics);

  final FirebaseCrashlytics _crashlytics;

  @override
  Future<void> setCollectionEnabled({required bool enabled}) =>
      _crashlytics.setCrashlyticsCollectionEnabled(enabled);

  @override
  Future<void> log(String message) => _crashlytics.log(message);

  @override
  Future<void> recordError(
    Object error,
    StackTrace? stack, {
    required bool fatal,
  }) => _crashlytics.recordError(error, stack, fatal: fatal);
}
