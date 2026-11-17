---
kind: standard
epic: 20261117-eficiencia-seguridad-del-worker-y-diagnostico
slice: C6
allowedDependencies:
  - firebase_core
  - firebase_crashlytics
---

# Firebase Crashlytics opcional y sin datos personales (`pubspec.yaml`, `bootstrap.dart`, `lib/core/logging/`, `android/settings.gradle.kts`, `android/app/build.gradle.kts`, `ios/Runner/AppDelegate.swift` o `Podfile` si hace falta, `.gitignore` de los archivos de Firebase, `docs/plataforma.md`, `docs/tiendas.md`)

## Objetivo

Tener en la app el reportero de fallos con Firebase Crashlytics, sin datos personales en los informes, que solo se enciende si Firebase arranca con la configuración de la persona y solo en release. Sin configuración la app arranca igual que hoy, con Crashlytics apagado. La configuración nativa opcional (Gradle, Xcode), el `.gitignore` y la documentación van en cortes aparte de la épica.

## Fuera de alcance

- Crear el proyecto de Firebase, registrar las apps o subir `google-services.json` / `GoogleService-Info.plist`: lo hace la persona con su cuenta.
- Plugins de Gradle de Google Services y Crashlytics, recolección nativa apagada por defecto (`AndroidManifest.xml`, `Info.plist`), fase de Xcode que copia el plist, `Podfile.lock`, `.gitignore`, `docs/plataforma.md` y `docs/tiendas.md`: cortes nuevos de la épica (Android, iOS y documentación).
- Analítica, registros (`log`) de `AppLogger`, identificador de usuario o claves personalizadas en los informes.
- Informar errores no fatales que hoy solo se registran con `AppLogger.e`: solo los no atrapados (`FlutterError.onError` y `PlatformDispatcher.onError`).

## Supuestos

- A1: `Firebase.initializeApp()` sin opciones lee la configuración nativa y lanza una excepción si no existe; atraparla basta para dejar Crashlytics apagado. Con solo los plugins de Dart agregados, sin plugins de Gradle ni plist, Android e iOS compilan.
  - impacto: alto
- A2: La recolección se fija desde Dart con `setCrashlyticsCollectionEnabled(!kDebugMode)`; apagarla también en lo nativo por defecto queda para los cortes de Android e iOS.
- A3: Datos personales posibles en un mensaje de error: nombres entre comillas, códigos de acceso (4 dígitos), ids de sala (hex), IP, URL, correos y UUID. El informe lleva el tipo del error y el mensaje limpio (comillas, URL, IP, correos, UUID, hex de 8 o más y números de 4 o más dígitos reemplazados), recortado a 500 caracteres, y la pila de Dart.

## Criterios de aceptación

- AC1: CUANDO no hay configuración de Firebase ENTONCES `flutter build apk --debug` compila y la app arranca con Crashlytics desactivado y sin errores.
- AC2: CUANDO la conexión con Firebase falla o no hay configuración ENTONCES `CrashReporter` queda desactivado y `report` no envía nada ni lanza.
- AC3: CUANDO Firebase arranca y la app corre en release ENTONCES los errores no atrapados de Flutter (`FlutterError.onError`) y de plataforma (`PlatformDispatcher.onError`) se informan como fatales con su pila y un mensaje sin datos personales (A3); en debug la recolección queda apagada y no se informa nada.
- AC4: CUANDO el mensaje de un error contiene un nombre entre comillas, un código de acceso, un id de sala, una IP, una URL, un correo o un UUID ENTONCES el informe no lo contiene y conserva el tipo del error.

## Diseño

- `lib/core/logging/crash_reporter.dart`: `CrashSink` (interfaz: `setCollectionEnabled`, `recordError`), `CrashReporter` (`disabled`, `start({connect, collect})`, `isEnabled`, `report(error, stack)`), `CrashReport` (excepción con tipo y mensaje limpio) y `sanitizeCrashMessage(String)`. Sin plugins, para probarlo con un sumidero falso.
- `lib/core/logging/firebase_crash_sink.dart`: `connectFirebaseCrashlytics()` inicializa Firebase y devuelve el sumidero sobre `FirebaseCrashlytics.instance`, o `null` si falla.
- `bootstrap.dart`: tras `ensureInitialized`, `CrashReporter.start(connect: connectFirebaseCrashlytics, collect: !kDebugMode)`; los dos manejadores registran con `AppLogger` como hoy y llaman a `report`.

## Archivos

- modificar pubspec.yaml — `firebase_core` y `firebase_crashlytics`.
- modificar pubspec.lock — resolución de las dependencias nuevas.
- crear lib/core/logging/crash_reporter.dart — reportero, sumidero y limpieza de mensajes.
- crear lib/core/logging/firebase_crash_sink.dart — conexión con Firebase y sumidero de Crashlytics.
- crear test/core/logging/crash_reporter_test.dart — pruebas de AC2, AC3 y AC4.
- modificar lib/bootstrap.dart — arrancar el reportero y usarlo en los manejadores de errores.

## Tareas

- [ ] T1: Reportero de fallos sin datos personales
  - files: lib/core/logging/crash_reporter.dart, test/core/logging/crash_reporter_test.dart
  - ac: AC2, AC3, AC4
  - verify: flutter test test/core/logging/crash_reporter_test.dart
- [ ] T2: Firebase Crashlytics como sumidero y arranque en `bootstrap`
  - files: pubspec.yaml, pubspec.lock, lib/core/logging/firebase_crash_sink.dart, lib/bootstrap.dart
  - ac: AC1, AC3
  - verify: flutter test test/bootstrap_test.dart test/bootstrap_locale_test.dart && flutter build apk --debug

## Riesgos

- R1: Una versión de Firebase recién publicada con fallos — se fija con `^` en la versión que resuelva `pub` y se comprueba compilando Android.
