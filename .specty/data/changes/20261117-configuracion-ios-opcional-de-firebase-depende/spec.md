---
kind: standard
epic: 20261117-eficiencia-seguridad-del-worker-y-diagnostico
slice: C11
---

# Configuración iOS opcional de Firebase, depende de C6 (fase Run Script en `ios/Runner.xcodeproj/project.pbxproj` que copia `ios/Runner/GoogleService-Info.plist` al paquete solo si existe, `FirebaseCrashlyticsCollectionEnabled=NO` en `ios/Runner/Info.plist`, `ios/Podfile.lock` tras `pod install`; `flutter build ios --no-codesign` sin configuración)

## Objetivo

Que la app de iOS use Firebase Crashlytics (C6) solo cuando la persona deja su `ios/Runner/GoogleService-Info.plist`, sin tocar el proyecto de Xcode: una fase de compilación lo copia al paquete si existe. Sin el archivo, la app compila y arranca igual que hoy, con la recolección nativa apagada por defecto.

## Fuera de alcance

- Crear el proyecto de Firebase o registrar la app de iOS: lo hace la persona con su cuenta.
- Agregar `GoogleService-Info.plist` como recurso del proyecto de Xcode o subirlo al repositorio; `.gitignore` y documentación (`docs/plataforma.md`, `docs/tiendas.md`): cortes aparte de la épica.
- Fase de subida de símbolos (`upload-symbols`/dSYM) de Crashlytics.
- Android (Gradle, `AndroidManifest.xml`).

## Supuestos

- A1: Sin `GoogleService-Info.plist`, `Firebase.initializeApp()` en iOS devuelve un error atrapable (no un fallo nativo), y C6 ya lo atrapa dejando Crashlytics apagado.
  - impacto: alto
- A2: `FirebaseCrashlyticsCollectionEnabled=NO` en `Info.plist` solo fija el valor por defecto; el `setCrashlyticsCollectionEnabled(!kDebugMode)` de C6 lo cambia en release cuando Firebase arranca.
- A3: El proyecto tiene `ENABLE_USER_SCRIPT_SANDBOXING = NO`, así que la fase puede leer un archivo que no declara como entrada (opcional).
- A4: Los pods de Firebase admiten el destino iOS 15.0 que ya usa el proyecto.

## Criterios de aceptación

- AC1: CUANDO no existe `ios/Runner/GoogleService-Info.plist` ENTONCES `flutter build ios --no-codesign` compila y el paquete `Runner.app` no contiene `GoogleService-Info.plist`.
- AC2: CUANDO existe `ios/Runner/GoogleService-Info.plist` ENTONCES la compilación lo copia a la raíz de `Runner.app`.
  - test: manual
- AC3: CUANDO se lee `ios/Runner/Info.plist` ENTONCES `FirebaseCrashlyticsCollectionEnabled` es `false`.
- AC4: CUANDO se compila tras `pod install` ENTONCES `ios/Podfile.lock` incluye los pods de `firebase_core` y `firebase_crashlytics` y no hay que regenerarlo.

## Diseño

- Fase «Copiar GoogleService-Info.plist» (`PBXShellScriptBuildPhase`, `alwaysOutOfDate = 1`) en el destino `Runner`, después de `Resources`: si existe `${SRCROOT}/Runner/GoogleService-Info.plist`, lo copia a `${TARGET_BUILD_DIR}/${UNLOCALIZED_RESOURCES_FOLDER_PATH}/`; si no, no hace nada. Corre antes de la firma final, así que el paquete firmado lo incluye.

## Archivos

- modificar ios/Runner.xcodeproj/project.pbxproj — fase de compilación que copia el plist si existe.
- modificar ios/Runner/Info.plist — `FirebaseCrashlyticsCollectionEnabled` en `false`.
- modificar ios/Podfile.lock — pods de Firebase tras `pod install`.

## Tareas

- [x] T1: Fase que copia el plist de Firebase y recolección nativa apagada
  - files: ios/Runner.xcodeproj/project.pbxproj, ios/Runner/Info.plist
  - ac: AC2, AC3
  - verify: plutil -lint ios/Runner/Info.plist ios/Runner.xcodeproj/project.pbxproj && test "$(/usr/libexec/PlistBuddy -c 'Print :FirebaseCrashlyticsCollectionEnabled' ios/Runner/Info.plist)" = false
- [ ] T2: Pods de Firebase y compilación de iOS sin configuración
  - files: ios/Podfile.lock
  - ac: AC1, AC4
  - verify: flutter build ios --no-codesign && test ! -e build/ios/iphoneos/Runner.app/GoogleService-Info.plist

## Riesgos

- R1: Si la persona agrega el plist también como recurso en Xcode, se copiaría dos veces — la fase sobrescribe el mismo archivo, sin conflicto.
