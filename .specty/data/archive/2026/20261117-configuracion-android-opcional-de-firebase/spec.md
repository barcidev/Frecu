---
kind: standard
epic: 20261117-eficiencia-seguridad-del-worker-y-diagnostico
slice: C10
---

# Configuración Android opcional de Firebase, depende de C6 (plugins `com.google.gms.google-services` 4.6.0 y `com.google.firebase.crashlytics` 3.0.8 con `apply false` en `android/settings.gradle.kts` y aplicados en `android/app/build.gradle.kts` solo si existe `android/app/google-services.json`; meta-data `firebase_crashlytics_collection_enabled=false` en `android/app/src/main/AndroidManifest.xml`; `.gitignore` de `google-services.json` y `GoogleService-Info.plist`)

## Objetivo

Preparar Android para Firebase Crashlytics (C6 ya añadió `firebase_core` y `firebase_crashlytics`) sin exigir un proyecto de Firebase: con `android/app/google-services.json` se aplican los plugins de Gradle; sin él la app compila igual. La recolección nativa arranca apagada y los archivos de configuración de Firebase no entran en git.

## Fuera de alcance

- Crear un proyecto de Firebase o añadir `google-services.json` / `GoogleService-Info.plist`.
- Cambios en iOS (Podfile, AppDelegate) o en el código Dart de C6.
- Subida de símbolos de NDK o mapeos de ofuscación.

## Supuestos

- A1: C6 ya está en develop y la app activa la recolección desde Dart (`setCrashlyticsCollectionEnabled`) cuando hay configuración.
  - impacto: alto
- A2: `com.google.gms.google-services` 4.6.0 y `com.google.firebase.crashlytics` 3.0.8 se resuelven desde `google()` / `gradlePluginPortal()` y son compatibles con AGP 9.1.0.

## Criterios de aceptación

- AC1: CUANDO se compila Android sin `android/app/google-services.json` ENTONCES `flutter build apk --debug` termina sin error y no aplica los plugins de Firebase.
- AC2: CUANDO existe `android/app/google-services.json` ENTONCES `android/app/build.gradle.kts` aplica `com.google.gms.google-services` y `com.google.firebase.crashlytics`, declarados con `apply false` y sus versiones en `android/settings.gradle.kts`.
  - test: manual
- AC3: CUANDO arranca la app ENTONCES el manifiesto declara `firebase_crashlytics_collection_enabled=false`, así la recolección nativa no empieza antes de que Dart la habilite.
- AC4: CUANDO alguien añade `google-services.json` o `GoogleService-Info.plist` ENTONCES git los ignora.

## Diseño

- `settings.gradle.kts`: `id("com.google.gms.google-services") version "4.6.0" apply false` y `id("com.google.firebase.crashlytics") version "3.0.8" apply false`.
- `app/build.gradle.kts`: tras el bloque `plugins`, `if (file("google-services.json").exists()) { apply(plugin = "com.google.gms.google-services"); apply(plugin = "com.google.firebase.crashlytics") }`.

## Archivos

- modificar android/settings.gradle.kts — declarar los dos plugins con `apply false`.
- modificar android/app/build.gradle.kts — aplicarlos solo si existe `google-services.json`.
- modificar android/app/src/main/AndroidManifest.xml — meta-data `firebase_crashlytics_collection_enabled=false`.
- modificar .gitignore — ignorar `google-services.json` y `GoogleService-Info.plist`.

## Tareas

- [x] T1: Plugins de Firebase opcionales en Gradle y recolección apagada en el manifiesto
  - files: android/settings.gradle.kts, android/app/build.gradle.kts, android/app/src/main/AndroidManifest.xml
  - ac: AC1, AC2, AC3
  - verify: flutter build apk --debug
- [x] T2: Ignorar los archivos de configuración de Firebase
  - files: .gitignore
  - ac: AC4
  - verify: git check-ignore -q android/app/google-services.json && git check-ignore -q ios/Runner/GoogleService-Info.plist

## Riesgos

- R1: El plugin de Crashlytics 3.0.8 podría no admitir AGP 9.1 — solo se aplica con `google-services.json`, así que la build sin Firebase no se rompe; se revisa al crear el proyecto de Firebase.

## Cierre

### Resumen

Android declara `com.google.gms.google-services` 4.6.0 y `com.google.firebase.crashlytics` 3.0.8 con `apply false` y los aplica solo si existe `android/app/google-services.json`; el manifiesto arranca con `firebase_crashlytics_collection_enabled=false` y git ignora `google-services.json` y `GoogleService-Info.plist`. `flutter build apk --debug` compila sin `google-services.json`.

### Desviaciones

- Ninguna.

### Decisiones

- Aplicar los plugins con `apply(plugin = …)` condicionado a `file("google-services.json").exists()` en vez de dentro del bloque `plugins`, que no admite condiciones.

### Pendientes

- Compilar con un `google-services.json` real para comprobar AC2 y la compatibilidad de Crashlytics 3.0.8 con AGP 9.1 (sin proyecto de Firebase aún).
