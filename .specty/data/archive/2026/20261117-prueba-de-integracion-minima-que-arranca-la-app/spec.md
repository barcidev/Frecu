---
kind: standard
epic: 20261117-eficiencia-seguridad-del-worker-y-diagnostico
slice: C8
allowedDependencies:
  - integration_test
---

# Prueba de integración mínima que arranca la app, depende de C6 (`integration_test/app_test.dart`, `integration_test` en `dev_dependencies` de `pubspec.yaml`, instrucciones en `docs/fases.md`)

## Objetivo

Hoy no hay ninguna prueba que arranque la app real (con `bootstrap`, plugins y Crashlytics opcional de C6) en un dispositivo. Este cambio añade una prueba de integración mínima que arranca `main()` en un simulador o emulador y comprueba que se llega a la primera pantalla, y deja escrito en `docs/fases.md` cómo correrla.

## Fuera de alcance

- Recorrer flujos (crear o unirse a una frecu, voz, permisos del sistema).
- Correrla en CI o en `flutter test` sin dispositivo.
- Cambiar código de `lib/`.

## Supuestos

- A1: `integration_test` es un paquete del SDK de Flutter (`sdk: flutter`), sin versión que fijar.
- A2: En una instalación limpia la primera pantalla tras la intro es el recorrido de la primera vez (`PermissionsPage`); con nombre guardado y recorrido completado es el inicio (`LobbyPage`). La prueba acepta cualquiera de las dos.
  - impacto: alto
- A3: La sala tiene animaciones en bucle (`FrLoop`), así que la prueba avanza con `pump` hasta un límite de tiempo en vez de `pumpAndSettle`.
- A4: `bootstrap` reemplaza `FlutterError.onError`; la prueba guarda el original y lo restaura al terminar para que el binding de pruebas no falle.

## Criterios de aceptación

- AC1: CUANDO se ejecuta `flutter test integration_test` con un simulador iOS o un emulador Android ENTONCES la prueba arranca la app real con `main()` y encuentra `PermissionsPage` o `LobbyPage` antes de 20 s, y pasa.
  - test: manual
- AC2: CUANDO se ejecutan `flutter analyze` y `flutter test` ENTONCES pasan sin errores con `integration_test` en `dev_dependencies`.
- AC3: CUANDO alguien lee `docs/fases.md` ENTONCES encuentra en «Pruebas requeridas» el comando para correr la prueba de integración y qué dispositivo usar.

## Archivos

- modificar pubspec.yaml — añade `integration_test` (`sdk: flutter`) a `dev_dependencies`.
- modificar pubspec.lock — refleja la dependencia nueva tras `flutter pub get`.
- crear integration_test/app_test.dart — prueba que arranca `main()` y espera la primera pantalla.
- modificar docs/fases.md — instrucciones para correr la prueba de integración.

## Tareas

- [x] T1: Dependencia y prueba de integración que arranca la app
  - files: pubspec.yaml, pubspec.lock, integration_test/app_test.dart
  - ac: AC1, AC2
  - verify: flutter analyze
- [x] T2: Instrucciones en docs/fases.md
  - files: docs/fases.md
  - ac: AC3
  - verify: grep -q "flutter test integration_test" docs/fases.md

## Riesgos

- R1: Un simulador con una frecu abierta ocupa el puerto 47800 del Mac — la prueba no abre frecu, así que no lo usa.

## Cierre

### Resumen

`integration_test` (SDK) en `dev_dependencies` e `integration_test/app_test.dart`, que arranca la app real con `main()` y comprueba que llega a `PermissionsPage` o `LobbyPage` en 20 s como máximo. `docs/fases.md` explica cómo correrla. AC1 comprobado a mano: `flutter test integration_test -d <iPhone 17 Pro>` pasó en el simulador (Crashlytics desactivado sin configuración).

### Desviaciones

- `ios/Podfile.lock` no se incluye: `pod install` le añadió el pod `integration_test` y también los de Firebase de C6, que son de C11. Se dejó fuera para no chocar con ese corte.

### Decisiones

- La prueba avanza con `pump` hasta un límite en vez de `pumpAndSettle` por las animaciones en bucle, y restaura `FlutterError.onError` porque `bootstrap` lo reemplaza.

### Pendientes

- Añadir el pod `integration_test` a `ios/Podfile.lock` junto con o después de C11 (anotado en la memoria de Specty).
- Correrla también en un emulador Android.
