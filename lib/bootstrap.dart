import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frecu/app/font_licenses.dart';
import 'package:frecu/core/logging/app_logger.dart';
import 'package:frecu/core/logging/crash_reporter.dart';
import 'package:frecu/core/logging/firebase_crash_sink.dart';
import 'package:frecu/features/settings/domain/entities/locale_preference.dart';
import 'package:frecu/features/settings/presentation/providers/preferences_provider.dart';
import 'package:frecu/i18n/strings.g.dart';

/// Si la app debe recoger informes de fallos: únicamente en compilaciones
/// `release` (`kReleaseMode`), nunca en `debug` ni `profile`.
bool shouldCollectCrashReports({bool? releaseMode}) =>
    releaseMode ?? kReleaseMode;

/// Inicialización global, control de errores y montaje del árbol de widgets.
Future<void> bootstrap(FutureOr<Widget> Function() builder) async {
  var crashReporter = CrashReporter.disabled;
  installErrorHandlers(() => crashReporter);

  WidgetsFlutterBinding.ensureInitialized();
  registerFontLicenses();
  // Crashlytics solo con la configuración de Firebase de la persona y solo
  // en release; sin ella queda desactivado. Arranca a la vez que se leen las
  // preferencias (ninguno de los dos lanza): el primer cuadro espera solo al
  // más lento.
  final (reporter, container) = await (
    CrashReporter.start(
      connect: connectFirebaseCrashlytics,
      collect: shouldCollectCrashReports(),
    ),
    createAppContainer(),
  ).wait;
  crashReporter = reporter;
  AppLogger.crashReporter = reporter;
  await applySavedLocale(container);

  final app = await builder();
  runApp(
    TranslationProvider(
      child: UncontrolledProviderScope(container: container, child: app),
    ),
  );
}

/// Registra con [AppLogger] los errores no atrapados de Flutter y de
/// plataforma y los informa con el reportero que devuelva [reporter] (se lee
/// en cada error, así sirve el que quede tras arrancar Firebase).
void installErrorHandlers(CrashReporter Function() reporter) {
  FlutterError.onError = (details) {
    AppLogger.e('FlutterError', details.exception, details.stack);
    reporter().report(details.exception, details.stack);
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    AppLogger.e('PlatformDispatcherError', error, stack);
    reporter().report(error, stack);
    return true;
  };
}

/// Crea el contenedor de providers de la app con las preferencias ya leídas,
/// para que el primer cuadro use el tema guardado.
///
/// Si no se pueden leer, lo registra y devuelve el contenedor igualmente: la
/// app arranca con el tema del sistema.
Future<ProviderContainer> createAppContainer() async {
  final container = ProviderContainer();
  try {
    await container.read(preferencesProvider.future);
  } on Object catch (e, st) {
    AppLogger.e('Error preloading preferences', e, st);
  }
  return container;
}

/// Aplica el idioma guardado en las preferencias ya leídas de [container].
///
/// Auto, sin preferencias leídas o con un valor desconocido, usa el idioma
/// del teléfono.
Future<AppLocale> applySavedLocale(ProviderContainer container) =>
    applyLocalePreference(
      container.read(preferencesProvider).value?.localePreference ??
          LocalePreference.auto,
    );
