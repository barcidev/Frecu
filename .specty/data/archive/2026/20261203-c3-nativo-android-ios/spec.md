---
kind: standard
epic: 20261203-auditoria-v1-correcciones
slice: C3
---

# Hardening nativo Android e iOS y configuracion de compilacion para tiendas

## Objetivo

Corregir los hallazgos nativos de seguridad, fiabilidad y preparacion de tiendas de la auditoria v1.0 (SEC-004, SEC-012, SEC-017, FUNC-002 y STORE-001) en las capas Android e iOS. Con esto se deshabilita el respaldo automatico de datos en Android, se protege la emulacion NFC HCE, se soporta ocultar controles de notificacion en pantalla bloqueada desde Dart, se evita colgar promesas de WebRTC en iOS y se bloquea firmar compilaciones release con la clave de depuracion.

## Fuera de alcance

- Modificar codigo Dart (`lib/`), backend (`cloud/`), web (`web/`) o documentacion (`docs/`).
- Exponer la preferencia de UI en Dart para `"lockScreenControls"` (corresponde al corte C4).
- Agregar nuevas dependencias a Gradle o CocoaPods, o modificar `ios/Podfile.lock`.
- Modificar `FrecuMediaSession.kt` o el comportamiento de `VolumePtt` y botones de audifonos.

## Supuestos

- A1: El parametro opcional `"lockScreenControls"` en `frecu/room_service` sera enviado por C4 en `start` (nivel raiz o dentro de `content`) y/o en `update` (nivel raiz del mapa), conservando el valor por defecto `true` cuando no se envia o es `null` para mantener retrocompatibilidad total.
- A2: En entornos sin `android/gradlew` (excluido por `android/.gitignore`), las verificaciones Gradle se ejecutan mediante `./gradlew` si existe o el binario de Gradle 9.3.1 en `$HOME/.gradle/wrapper/dists/`.
- A3: En iOS `ShareAudioReceiver.swift`, tanto `createAnswer` (`setRemoteDescription` y `answer`) como `setLocalAnswer` (`setLocalDescription`) comparten el mismo riesgo de reemplazo o cierre del enlace en vuelo y deben resolver con `FlutterError(code: "cancelled", message: "superseded", details: nil)` exactamente una vez.

## Criterios de aceptación

- AC1: CUANDO se inspecciona `android/app/src/main/AndroidManifest.xml` ENTONCES el elemento `<application>` declara `android:allowBackup="false"` y el archivo es XML valido.
- AC2: CUANDO el dispositivo esta bloqueado o se ejecuta `MainActivity.cleanUpFlutterEngine` ENTONCES `android/app/src/main/res/xml/frecu_apdu_service.xml` exige `android:requireDeviceUnlock="true"` y `FrecuNfcHostService.uninstall()` limpia `ndefFile = null` y desinstala el handler del canal `frecu/nfc_host`.
- AC3: CUANDO Dart invoca `start` o `update` en `frecu/room_service` con el argumento booleano opcional `"lockScreenControls"` ENTONCES `FrecuRoomService` guarda el valor (por defecto `true` si falta o es `null` en `start`, conservando el actual si se omite en `update`, y reiniciandolo a `true` en `stop`), re-renderiza la notificacion cuando el valor cambia aunque no cambie el resto del contenido, y construye la notificacion con `NotificationCompat.VISIBILITY_PUBLIC` si es `true` o `NotificationCompat.VISIBILITY_PRIVATE` (con `publicVersion` sin botones ni detalles de la frecu) si es `false`.
- AC4: CUANDO una llamada asincrona de `ShareAudioReceiver.swift` (`setRemoteDescription`, `answer` o `setLocalDescription`) queda invalidada porque `self.links[peerId] !== link`, el enlace se cierra (`closePeer`), se reemplaza por un nuevo `createAnswer` o `self` se libera ENTONCES el `FlutterResult` se invoca exactamente una vez en el hilo principal con `FlutterError(code: "cancelled", message: "superseded", details: nil)`.
- AC5: CUANDO se inspecciona `ios/Runner/Info.plist` ENTONCES contiene `<key>ITSAppUsesNonExemptEncryption</key>` con `<false/>` y supera `plutil -lint`.
- AC6: CUANDO falta `android/key.properties` ENTONCES `android/app/build.gradle.kts` no aplica fallback silencioso a la firma `debug` en `buildTypes.release`, permite configurar Gradle y compilar tareas `debug`/`profile`/`test` sin errores, y lanza `GradleException` con mensaje explicito mencionando `android/key.properties` al invocar tareas de compilacion/empaquetado `Release` (`bundleRelease`, `assembleRelease`, etc., verificable incluso con `--dry-run`).

## Diseño

- **NFC HCE (`FrecuNfcHost.kt` y `MainActivity.kt`)**: guardar referencia `private var methods: MethodChannel? = null` en el `companion object` de `FrecuNfcHostService` y agregar `fun uninstall()` que llame `methods?.setMethodCallHandler(null)`, `methods = null` y `ndefFile = null`, siguiendo el patron de `FrecuRoomService.uninstall`. Invocar `FrecuNfcHostService.uninstall()` desde `MainActivity.cleanUpFlutterEngine`.
- **Visibilidad en pantalla bloqueada (`FrecuRoomService.kt`)**: almacenar `private var lockScreenControls = true` en el `companion object` y `private var shownLockScreenControls: Boolean? = null` en la instancia del servicio para detectar cambios en `render()`. En `start`, leer `"lockScreenControls"` del mapa raiz o de `"content"` con fallback `true`; en `update`, actualizar si viene como `Boolean`; en `stop`, restablecer a `true`. En `build()`, asignar `VISIBILITY_PUBLIC` si `lockScreenControls` es `true` o `VISIBILITY_PRIVATE` con `setPublicVersion(...)` minima (solo icono, nombre del canal, ongoing y silenciosa, sin acciones ni detalles de sala) si es `false`.
- **No fugar `FlutterResult` (`ShareAudioReceiver.swift`)**: introducir `OnceFlutterResult` (con `NSLock`, entrega garantizada en el hilo principal exactamente una vez y cancelacion automatica en `deinit`) rastreada por `ReceiverLink`. Al cerrar o reemplazar un enlace en `ReceiverLink.close()` o al fallar el `guard let self, self.links[peerId] === link` en `setRemoteDescription`, `answer` o `setLocalDescription`, se invoca `cancel()` devolviendo `FlutterError(code: "cancelled", message: "superseded", details: nil)`. Agregar pruebas unitarias de `OnceFlutterResult` en `ios/RunnerTests/RunnerTests.swift`.
- **Firma release Android (`android/app/build.gradle.kts`)**: asignar `signingConfig = signingConfigs.findByName("release")` sin `?: signingConfigs.getByName("debug")`. Registrar un hook `gradle.taskGraph.whenReady` usando `appPrefix = "${project.path}:"` (sin acceder a `task.project` para compatibilidad con Gradle 9) que valide la existencia de `android/key.properties` solo cuando el grafo incluya tareas de empaquetado/firma `Release` (`assemble*`, `bundle*`, `package*`, `sign*`, `install*`, `publish*` que contengan `"Release"`), lanzando `GradleException` si falta.

## Archivos

- modificar android/app/src/main/AndroidManifest.xml — declarar `android:allowBackup="false"` en `<application>` (SEC-004).
- modificar android/app/src/main/res/xml/frecu_apdu_service.xml — cambiar `android:requireDeviceUnlock="false"` a `"true"` (SEC-012).
- modificar android/app/src/main/kotlin/com/frecu/frecu/FrecuNfcHost.kt — guardar referencia al `MethodChannel` y agregar `uninstall()` que limpia `ndefFile = null` y el handler (SEC-012).
- modificar android/app/src/main/kotlin/com/frecu/frecu/MainActivity.kt — invocar `FrecuNfcHostService.uninstall()` en `cleanUpFlutterEngine` (SEC-012).
- modificar android/app/src/main/kotlin/com/frecu/frecu/FrecuRoomService.kt — soportar `"lockScreenControls"` en `start`/`update` y aplicar `VISIBILITY_PUBLIC` / `VISIBILITY_PRIVATE` en `build()` (SEC-017).
- modificar ios/Runner/ShareAudioReceiver.swift — garantizar invocacion unica de `FlutterResult` con `cancelled/superseded` en callbacks invalidados o enlaces reemplazados (FUNC-002).
- modificar ios/RunnerTests/RunnerTests.swift — agregar pruebas unitarias para `OnceFlutterResult` (FUNC-002).
- modificar ios/Runner/Info.plist — declarar `ITSAppUsesNonExemptEncryption` en `false` (STORE-001).
- modificar android/app/build.gradle.kts — quitar fallback a firma `debug` en `release` y validar `android/key.properties` con `GradleException` en tareas `Release` (STORE-001).

## Tareas

- [x] T1: Deshabilitar Auto Backup y endurecer NFC HCE en Android
  - files: android/app/src/main/AndroidManifest.xml, android/app/src/main/res/xml/frecu_apdu_service.xml, android/app/src/main/kotlin/com/frecu/frecu/FrecuNfcHost.kt, android/app/src/main/kotlin/com/frecu/frecu/MainActivity.kt
  - ac: AC1, AC2
  - verify: xmllint --noout android/app/src/main/AndroidManifest.xml android/app/src/main/res/xml/frecu_apdu_service.xml && (cd android && (test -x ./gradlew && ./gradlew :app:compileDebugKotlin --console=plain || "$HOME"/.gradle/wrapper/dists/gradle-9.3.1-all/*/gradle-9.3.1/bin/gradle :app:compileDebugKotlin --console=plain))
- [x] T2: Soportar lockScreenControls y visibilidad privada en FrecuRoomService
  - files: android/app/src/main/kotlin/com/frecu/frecu/FrecuRoomService.kt
  - ac: AC3
  - verify: (cd android && (test -x ./gradlew && ./gradlew :app:compileDebugKotlin --console=plain || "$HOME"/.gradle/wrapper/dists/gradle-9.3.1-all/*/gradle-9.3.1/bin/gradle :app:compileDebugKotlin --console=plain))
- [x] T3: Evitar fugas de FlutterResult en ShareAudioReceiver.swift y agregar tests iOS
  - files: ios/Runner/ShareAudioReceiver.swift, ios/RunnerTests/RunnerTests.swift
  - ac: AC4
  - verify: swiftc -parse ios/Runner/ShareAudioReceiver.swift ios/RunnerTests/RunnerTests.swift
- [x] T4: Declarar ITSAppUsesNonExemptEncryption en iOS y bloquear fallback debug en release Android
  - files: ios/Runner/Info.plist, android/app/build.gradle.kts
  - ac: AC5, AC6
  - verify: plutil -lint ios/Runner/Info.plist && (cd android && GRADLE=$(test -x ./gradlew && echo ./gradlew || echo "$HOME"/.gradle/wrapper/dists/gradle-9.3.1-all/*/gradle-9.3.1/bin/gradle) && $GRADLE :app:compileDebugKotlin --console=plain && out=$($GRADLE :app:bundleRelease --dry-run --console=plain 2>&1); rc=$?; test $rc -ne 0 && echo "$out" | grep -q "key.properties") && flutter analyze

## Riesgos

- R1: El hook `whenReady` en `android/app/build.gradle.kts` podria bloquear tareas de prueba si filtra demasiado amplio por `"Release"` — mitigacion: filtrar solo tareas del subproyecto `:app` cuyos nombres empiecen por `assemble`, `bundle`, `package`, `sign`, `install` o `publish` y contengan `"Release"`, verificando explicitamente `:app:compileDebugKotlin`, `:app:tasks` y `:app:bundleRelease --dry-run`.
- R2: En `ShareAudioReceiver.swift`, invocar `FlutterResult` dos veces (por cierre del enlace y por el callback posterior de WebRTC) provocaria un fallo en el motor Flutter — mitigacion: encapsular cada callback en `OnceFlutterResult` con `NSLock` para garantizar invocacion exactamente una vez en el hilo principal.

## Cierre

### Resumen

Se implementaron las correcciones nativas Android e iOS y de compilacion para tiendas del corte C3 (SEC-004, SEC-012, SEC-017, FUNC-002 y STORE-001):

- SEC-004: `android:allowBackup="false"` en `android/app/src/main/AndroidManifest.xml`.
- SEC-012: `android:requireDeviceUnlock="true"` en `android/app/src/main/res/xml/frecu_apdu_service.xml`, `FrecuNfcHostService.uninstall()` en `android/app/src/main/kotlin/com/frecu/frecu/FrecuNfcHost.kt` e invocacion desde `MainActivity.cleanUpFlutterEngine`.
- SEC-017: soporte del argumento booleano opcional `"lockScreenControls"` (por defecto `true`) en `start` y `update` del canal `frecu/room_service` en `android/app/src/main/kotlin/com/frecu/frecu/FrecuRoomService.kt`, alternando entre `NotificationCompat.VISIBILITY_PUBLIC` y `NotificationCompat.VISIBILITY_PRIVATE` con `publicVersion` sin botones ni detalles de sala cuando es `false`.
- FUNC-002: `OnceFlutterResult` y seguimiento por enlace en `ios/Runner/ShareAudioReceiver.swift` para resolver siempre una unica vez con `FlutterError(code: "cancelled", message: "superseded", details: nil)` cuando una llamada en vuelo queda invalidada, mas tres pruebas unitarias `testAC4_*` en `ios/RunnerTests/RunnerTests.swift`.
- STORE-001: `ITSAppUsesNonExemptEncryption` en `false` en `ios/Runner/Info.plist`, eliminacion del fallback a firma `debug` en `buildTypes.release` de `android/app/build.gradle.kts` y validacion en `gradle.taskGraph.whenReady` con `GradleException` al invocar tareas `Release` sin `android/key.properties`.

### Desviaciones

- Ninguna respecto al alcance aprobado. Al estar `android/gradlew` en `android/.gitignore`, las verificaciones Gradle se ejecutaron con el binario local de Gradle 9.3.1 ya presente en `$HOME/.gradle/wrapper/dists/`. En iOS se valido la sintaxis con `swiftc -parse` y la logica de `OnceFlutterResult` con `swift` sin correr `pod install` para no alterar `ios/Podfile.lock`.

### Decisiones

- En `FrecuRoomService.kt`, `start` acepta `"lockScreenControls"` tanto en la raiz del mapa como dentro de `"content"` (con valor por defecto `true`), `update` actualiza el valor solo si llega un `Boolean` (y evita sobrescribir el contenido si solo se envia `"lockScreenControls"`), y `render()` compara tambien `shownLockScreenControls` para forzar la republicacion de la notificacion al cambiar el ajuste.
- En `ShareAudioReceiver.swift`, se encapsulo cada callback en `OnceFlutterResult` con `NSLock` y cancelacion en `ReceiverLink.close()` y `deinit`, protegiendo `setRemoteDescription`, `answer` y `setLocalDescription` contra promesas colgadas y doble invocacion de `FlutterResult`.
- En `android/app/build.gradle.kts`, el chequeo usa `task.path.startsWith("${project.path}:")` en lugar de `task.project` para compatibilidad con Gradle 9, validando solo tareas de empaquetado/firma `Release` sin afectar `tasks`, `debug`, `profile` ni `test`.

### Pendientes

- C4 conectara la preferencia de interfaz en Dart enviando el parametro `"lockScreenControls"` por el canal `frecu/room_service` en `start` y `update`.
- Ejecutar la suite `RunnerTests` en Xcode una vez instalados los Pods en la integracion iOS para correr `testAC4_*` dentro del target `RunnerTests`.
- AC1, AC2, AC3, AC5 y AC6 se verificaron mediante compilacion Kotlin, `xmllint`, `plutil -lint`, `flutter analyze` y pruebas `--dry-run` de Gradle; no tienen tests unitarios nativos en Android (el proyecto no tiene suite JUnit en `android/app/src/test`).
