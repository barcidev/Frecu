---
kind: standard
epic: 20261203-auditoria-v1-correcciones
slice: C2
allowedDependencies:
  - flutter_secure_storage
  - crypto
---

# Almacenamiento seguro, ajustes de pantalla bloqueada y dependencias Flutter

## Objetivo

Endurecer el almacenamiento y los ajustes del cliente Flutter: mover las credenciales de zona Wi-Fi (`settings.hotspot`) a almacenamiento seguro cifrado con migración automática desde `SharedPreferencesAsync`, exponer el ajuste `lockScreenControls` en preferencias, traducciones e interfaz de Ajustes, añadir las dependencias `flutter_secure_storage` y `crypto` y verificar la viabilidad de actualizar `freezed` y `riverpod_analyzer_utils`.

## Fuera de alcance

- Cifrado BLE GATT y rate limit por central (`lib/features/bluetooth_invite/**`) y cambio de `lib/bootstrap.dart`: movidos al corte C8 de la épica.
- Cablear `Preferences.lockScreenControls` hacia `ForegroundServiceDataSource` o código nativo Android/iOS (corresponde a C3/C4).
- Cambios en `cloud/`, `web/`, `android/`, `ios/`, `docs/`, `lib/features/room/**` o `lib/features/location/**`.
- Migración mayor a `freezed` 4.x o actualización de dependencias incompatibles con `analyzer 12.1.0`.

## Supuestos

- A1: `flutter_secure_storage` 11.2.0 utiliza `const AndroidOptions()` (Android KeyStore con RSA-OAEP + AES-GCM, sin `encryptedSharedPreferences` eliminado en v10+) e `IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device)`.
  - impacto: alto
- A2: `freezed` (`3.2.6-dev.1`) y `riverpod_analyzer_utils` (`1.0.0-dev.10`) se verifican con `flutter pub upgrade` selectivo; si el solver los retiene por restricciones de `freezed ^3.1.0` y `analyzer 12.1.0`, se conserva el lockfile limpio y se documenta en el cierre.
- A3: En pruebas de widgets existentes que cargan `PreferencesRepositoryImpl` sin mock propio, `FlutterSecureStorage.setMockInitialValues({})` en `test/flutter_test_config.dart` evita `MissingPluginException` y mantiene el comportamiento aislado en memoria.

## Criterios de aceptación

- AC1: CUANDO se añaden `flutter_secure_storage` y `crypto` a `pubspec.yaml`, se resuelve `pubspec.lock` y se evalúa la actualización selectiva de `freezed` y `riverpod_analyzer_utils` ENTONCES el proyecto analiza limpio (`flutter analyze`) y las pruebas existentes siguen pasando.
- AC2: CUANDO se guarda `settings.hotspot` en `PreferencesRepositoryImpl` ENTONCES se almacena exclusivamente en `SecureKeyValueStore` (no en `SharedPreferencesAsync`); CUANDO se borra (`saveHotspot(null)`) ENTONCES se elimina de ambos almacenes; CUANDO el almacén seguro falla ENTONCES devuelve `Result.failure` sin lanzar.
- AC3: CUANDO al cargar preferencias no existe `settings.hotspot` en `SecureKeyValueStore` pero sí existe en `SharedPreferencesAsync` ENTONCES se migra automáticamente al almacén seguro, se borra de `SharedPreferencesAsync` y se devuelven las credenciales migradas.
- AC4: CUANDO se consultan o modifican las preferencias ENTONCES `Preferences.lockScreenControls` tiene valor por defecto `true`, se persiste en `'settings.lock_screen_controls'` mediante `PreferencesRepository.setLockScreenControls(bool enabled)` y se expone en `PreferencesNotifier.setLockScreenControls(bool enabled)`.
- AC5: CUANDO se abre `SettingsPage` ENTONCES aparece el interruptor «Controles en pantalla bloqueada» (con traducciones `es` y `en` desde slang) conectado a `preferencesProvider`, encendido por defecto, y al cambiarlo se persiste o avisa con `FrToast` si falla el guardado.

## Diseño

- **SEC-004 (`SecureKeyValueStore` y `PreferencesRepositoryImpl`):** Interfaz `SecureKeyValueStore` (`read`, `write`, `delete`) en `lib/features/settings/data/datasources/secure_key_value_store.dart` implementada por `FlutterSecureKeyValueStore` sobre `FlutterSecureStorage(aOptions: AndroidOptions(), iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device))`. `PreferencesRepositoryImpl` recibe `SecureKeyValueStore? secureStore` (por defecto `FlutterSecureKeyValueStore()`). En `load()`, lee `hotspotKey` del almacén seguro; si es nulo y existe en `SharedPreferencesAsync`, si el JSON es válido lo escribe en el almacén seguro antes de borrarlo de `SharedPreferencesAsync` (si es corrupto solo borra la entrada heredada). En `saveHotspot(hotspot)`, escribe en el almacén seguro y borra cualquier remanente en `SharedPreferencesAsync`; en `saveHotspot(null)`, borra de ambos almacenes. En `test/flutter_test_config.dart` se inicializa `FlutterSecureStorage.setMockInitialValues({})`.
- **SEC-017 (`lockScreenControls`):** Campo `@Default(true) bool lockScreenControls` en `Preferences`; método `Future<Result<void>> setLockScreenControls(bool enabled)` en `PreferencesRepository`, `PreferencesRepositoryImpl` (clave `'settings.lock_screen_controls'`) y `PreferencesNotifier`. Claves `settings.lockScreenControls.title` y `settings.lockScreenControls.subtitle` en `lib/i18n/strings.i18n.json` y `lib/i18n/strings_en.i18n.json` (regenerando con `dart run slang`). En `SettingsPage` (`_TalkModeGroup`), fila `SettingsRow` con `FrToggle(key: Key('lock_screen_controls_toggle'))` y `_saveOrWarn`.
- **SEC-016 (dependencias):** Añadir `flutter_secure_storage` y `crypto` en `pubspec.yaml`, comprobar `flutter pub upgrade` selectivo sobre `freezed` y `riverpod_analyzer_utils` y documentar el resultado en el cierre.

## Archivos

- modificar pubspec.yaml — añadir dependencias directas `flutter_secure_storage` y `crypto`
- modificar pubspec.lock — resolución de dependencias tras `flutter pub get` y revisión SEC-016
- crear lib/features/settings/data/datasources/secure_key_value_store.dart — interfaz `SecureKeyValueStore` e implementación sobre `FlutterSecureStorage`
- modificar lib/features/settings/domain/entities/preferences.dart — añadir `@Default(true) bool lockScreenControls`
- modificar lib/features/settings/domain/repositories/preferences_repository.dart — añadir `setLockScreenControls(bool enabled)`
- modificar lib/features/settings/data/repositories/preferences_repository_impl.dart — guardar/migrar/borrar `settings.hotspot` en almacenamiento seguro y persistir `settings.lock_screen_controls`
- modificar lib/features/settings/presentation/providers/preferences_provider.dart — inyectar `FlutterSecureKeyValueStore` y exponer `setLockScreenControls(bool enabled)`
- modificar lib/features/settings/presentation/pages/settings_page.dart — interruptor de controles en pantalla bloqueada
- modificar lib/i18n/strings.i18n.json — claves en español para controles en pantalla bloqueada
- modificar lib/i18n/strings_en.i18n.json — claves en inglés para controles en pantalla bloqueada
- modificar test/flutter_test_config.dart — inicializar `FlutterSecureStorage.setMockInitialValues({})`
- modificar test/features/settings/data/preferences_repository_test.dart — pruebas de almacenamiento seguro, migración, borrado dual, fallos y `lockScreenControls`
- crear test/features/settings/presentation/lock_screen_controls_test.dart — pruebas de `Preferences`, `PreferencesNotifier.setLockScreenControls` e interruptor en `SettingsPage` (ES/EN y error de guardado)

## Tareas

- [x] T1: Añadir `flutter_secure_storage` y `crypto` en `pubspec.yaml`, resolver `pubspec.lock`, configurar mock global en `test/flutter_test_config.dart` y verificar SEC-016
  - files: pubspec.yaml, pubspec.lock, test/flutter_test_config.dart
  - ac: AC1
  - verify: flutter analyze && flutter test test/features/settings/data/preferences_repository_test.dart
- [x] T2: Implementar `SecureKeyValueStore` y migrar `settings.hotspot` en `PreferencesRepositoryImpl` con sus pruebas (SEC-004)
  - files: lib/features/settings/data/datasources/secure_key_value_store.dart, lib/features/settings/data/repositories/preferences_repository_impl.dart, lib/features/settings/presentation/providers/preferences_provider.dart, test/features/settings/data/preferences_repository_test.dart
  - ac: AC2, AC3
  - verify: flutter test test/features/settings/data/preferences_repository_test.dart test/features/lobby/presentation/local_network_step_test.dart test/features/lobby/presentation/new_room_test.dart
- [x] T3: Añadir `lockScreenControls` en `Preferences`, `PreferencesRepository`, `PreferencesRepositoryImpl` y `PreferencesNotifier` con pruebas (SEC-017)
  - files: lib/features/settings/domain/entities/preferences.dart, lib/features/settings/domain/repositories/preferences_repository.dart, lib/features/settings/data/repositories/preferences_repository_impl.dart, lib/features/settings/presentation/providers/preferences_provider.dart, test/features/settings/data/preferences_repository_test.dart
  - ac: AC4
  - verify: flutter test test/features/settings/domain/preferences_test.dart test/features/settings/data/preferences_repository_test.dart test/features/settings/presentation/preferences_provider_test.dart
- [x] T4: Añadir claves i18n (`slang`) e interruptor en `SettingsPage` con pruebas y verificación completa (SEC-017)
  - files: lib/i18n/strings.i18n.json, lib/i18n/strings_en.i18n.json, lib/features/settings/presentation/pages/settings_page.dart, test/features/settings/presentation/lock_screen_controls_test.dart
  - ac: AC4, AC5
  - verify: flutter analyze && flutter test

## Riesgos

- R1: Pruebas existentes de widgets que usan `PreferencesRepositoryImpl` sin mockear `FlutterSecureStorage` podrían lanzar `MissingPluginException` — se inicializa `FlutterSecureStorage.setMockInitialValues({})` en `test/flutter_test_config.dart`.
- R2: Actualizar `freezed` a 4.x alteraría archivos generados fuera del alcance de C2 — se verifica con actualización selectiva y solo se conservan cambios compatibles con el alcance.

## Cierre

### Resumen

- **SEC-004 (almacenamiento seguro):** Se añadieron `flutter_secure_storage` (`^11.2.0`) y `crypto` (`^3.0.8`) en `pubspec.yaml`, se creó `SecureKeyValueStore` y `FlutterSecureKeyValueStore` (con `AndroidOptions.defaultOptions` KeyStore RSA-OAEP + AES-GCM y `IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device)`), y se actualizó `PreferencesRepositoryImpl` para guardar, leer y borrar `settings.hotspot` exclusivamente en almacenamiento seguro con migración automática y borrado dual de copias heredadas en `SharedPreferencesAsync`. Se inicializó `FlutterSecureStorage.setMockInitialValues({})` en `test/flutter_test_config.dart`.
- **SEC-017 (controles en pantalla bloqueada):** Se añadió `@Default(true) bool lockScreenControls` en `Preferences`, la clave `'settings.lock_screen_controls'` y `setLockScreenControls(bool enabled)` en `PreferencesRepository`, `PreferencesRepositoryImpl` y `PreferencesNotifier`, las claves `settings.lockScreenControls.{title,subtitle}` en español e inglés regeneradas con `dart run slang`, y el interruptor `FrToggle(key: Key('lock_screen_controls_toggle'))` en `SettingsPage` (`_TalkModeGroup`).
- **SEC-016 (dependencias):** `flutter pub upgrade --dry-run freezed riverpod_generator riverpod_analyzer_utils` confirmó `No dependencies would change`; el solver mantiene `freezed 3.2.6-dev.1` y `riverpod_analyzer_utils 1.0.0-dev.10` por la restricción `freezed: ^3.1.0` y `analyzer 12.1.0` (los estables `freezed 4.0.x` y `riverpod_analyzer_utils 1.0.0` requieren salto mayor a Freezed 4 y `analyzer 13.3.0`).
- **Verificación:** `dart run slang`, `dart run build_runner build -d`, `flutter analyze` (0 issues) y `flutter test` completo pasaron sin fallos, incluyendo pruebas unitarias de almacenamiento seguro, migración automática, borrado dual, `PreferencesNotifier.setLockScreenControls` y pruebas de widget de `SettingsPage` en ES/EN y error de guardado.

### Desviaciones

- Se aprobó `.flutter-plugins-dependencies` en T1 (solicitud S1) por ser regenerado automáticamente por `flutter pub get` al añadir el plugin `flutter_secure_storage`.
- En `FlutterSecureKeyValueStore.defaultStorage` se omitió el argumento redundante `aOptions: AndroidOptions()` para cumplir `avoid_redundant_argument_values` y `use_named_constants`, manteniendo el valor por defecto `AndroidOptions.defaultOptions` (KeyStore RSA-OAEP + AES-GCM).
- Se extrajeron `_readBool`/`_readEnum` en `PreferencesRepositoryImpl` y `_defaultTalkModeRow`/`_toggleRow` en `_TalkModeGroup` para cumplir los límites de complejidad ciclomática y longitud de función de `specty check`.

### Decisiones

- En `flutter_secure_storage` 11.2.0 `AndroidOptions.defaultOptions` (RSA-OAEP + AES-GCM en Android KeyStore, sin respaldo) reemplaza el antiguo `encryptedSharedPreferences` eliminado en v10+.
- En la migración automática de `settings.hotspot`, primero se escribe en `SecureKeyValueStore` y solo después se borra de `SharedPreferencesAsync` para evitar pérdida de credenciales ante fallos de escritura; si la entrada heredada está corrupta, solo se elimina sin escribir basura en el almacén seguro.
- Se conservó el lockfile funcional en Freezed 3 (`freezed 3.2.6-dev.1`, `riverpod_analyzer_utils 1.0.0-dev.10`) en lugar de forzar un salto mayor a Freezed 4 fuera del alcance de C2.

### Pendientes

- Cablear `Preferences.lockScreenControls` hacia `ForegroundServiceDataSource` y controles nativos en pantalla bloqueada (planificado en C4).
- Evaluar en una tarea dedicada la migración mayor a `freezed` 4.x / `analyzer` 13+ para salir de `freezed 3.2.6-dev.1` y `riverpod_analyzer_utils 1.0.0-dev.10`.
- `lib/features/settings/presentation/pages/settings_page.dart` quedó en 305 líneas de código (aviso > 300 de Specty); no se dividió aquí por mantenerse cohesionado.
