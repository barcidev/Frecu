---
kind: standard
epic: 20261202-fluidez-60-fps-y-fallos
slice: C12
---

# Prueba de rendimiento en teléfono, formato y `Podfile.lock` (`integration_test/perf_test.dart`, `test_driver/perf_driver.dart`, `docs/fases.md`, `ios/Podfile.lock`, formato de `test/features/room/data/wind_features_test.dart`)

## Objetivo

Dejar una prueba de rendimiento que se repite en cualquier teléfono: recorre la app real por las escenas que hoy dan tirones (la onda al entrar a «Crear frecu», sus pasos y Ajustes) y resume por escena los tiempos de build y raster de cada frame. Además deja limpio el formato de Dart y `ios/Podfile.lock` con el pod `integration_test` (P399).

## Fuera de alcance

- Medir y comparar con la medición de partida de la épica: es C13, en el SM-S948B.
- Crear la red de la frecu o abrir una frecu durante la prueba: no pulsa «Crear la red» ni abre la sala, así que la sala y la hoja Invitar no están en el recorrido.
- Pasar el recorrido de la primera vez (bienvenida, nombre y permisos) desde la prueba: si aparece, la prueba lo dice y termina.
- Hacer fallar la prueba por tiempos: solo informa; no hay umbrales.
- Cambiar código de `lib/`.

## Supuestos

- A1: `FrameTiming.frameNumber` y `PlatformDispatcher.instance.frameData.frameNumber` usan la misma numeración del motor en Android e iOS, así que cada escena se queda con sus frames por número aunque el motor entregue los `FrameTiming` en lotes (cada ~100 ms en profile).
  - impacto: alto
- A2: Con `framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive` el motor pide frames con el vsync, como en la app normal, y `tester.pump` y `tester.timedDrag` del binding vivo esperan tiempo real, así que cada escena dura lo mismo que en uso.
- A3: El paso 2 de «Crear frecu» es «La red de la frecu» en Android (`LocalNetworkStep`), que no crea la red hasta pulsar «Crear la red», y la guía de la zona Wi-Fi en iPhone; volver dos veces sale al inicio sin encender nada.
- A4: `flutter build ios --simulator --debug` corre `pod install` y solo añade `integration_test` a `ios/Podfile.lock`.

## Criterios de aceptación

- AC1: CUANDO se ejecuta `flutter drive --profile --driver=test_driver/perf_driver.dart --target=integration_test/perf_test.dart -d <id>` en un teléfono que ya pasó el recorrido de la primera vez ENTONCES recorre, en este orden, el inicio en reposo (~2 s), inicio → «Crear frecu» (onda), paso 1 → «Seguir» → paso 2, volver al paso 1, volver al inicio, entrar a Ajustes (deslizamiento), desplazarse en Ajustes y volver al inicio; escribe en `build/perf_frames.json`, por escena, el número de frames, p50, p90 y p99 de build y de raster en ms y el % de frames por encima de 8 ms y de 16 ms, e imprime esa misma tabla legible.
  - test: manual
- AC2: CUANDO la primera pantalla de la app es el recorrido de la primera vez ENTONCES la prueba lo dice en la consola y en el resultado, y termina sin fallar.
  - test: manual
- AC3: CUANDO se lee `docs/fases.md` ENTONCES explica cómo correr la prueba (`flutter drive --profile --driver=test_driver/perf_driver.dart --target=integration_test/perf_test.dart -d <id>`), que se mide en modo profile en un teléfono real (no en simulador ni en debug) que ya pasó el recorrido de la primera vez, y dónde queda el resultado.
  - test: manual
- AC4: CUANDO se ejecuta `dart format --output=none --set-exit-if-changed lib test integration_test test_driver` ENTONCES no hay cambios.
- AC5: CUANDO se lee `ios/Podfile.lock` ENTONCES incluye el pod `integration_test` en PODS, DEPENDENCIES, EXTERNAL SOURCES y SPEC CHECKSUMS, sin otros cambios (P399).

## Diseño

- `integration_test/perf_test.dart`: un solo `testWidgets`. Arranca `app.main()` como `app_test.dart` (restaura `FlutterError.onError` y avanza con `pump`, porque hay bucles), con `binding.framePolicy = fullyLive`. Espera la primera pantalla y a que se quite la intro (`FrecuIntro`). Si es `PermissionsPage`, deja en `binding.reportData` que se saltó, lo imprime y termina.
- Un `TimingsCallback` registrado con `SchedulerBinding.instance.addTimingsCallback` guarda todos los `FrameTiming`. Cada escena anota `PlatformDispatcher.instance.frameData.frameNumber` al empezar y al terminar; al final se espera (hasta 5 s) a que lleguen los `FrameTiming` del último frame y cada escena se queda con los de número en (inicio, fin].
- Escenas con nombre: `inicio_reposo`, `onda_crear_frecu`, `paso1_a_paso2`, `volver_a_paso1`, `volver_al_inicio`, `ajustes_entrar`, `ajustes_desplazar`, `ajustes_volver`. Cada una dura un tiempo fijo de reloj (su transición más un margen) para que las repeticiones se comparen.
- Botones por el texto de `t.`: `FrButton.label` (`t.lobby.createRoom`, `t.lobby.newRoom.reach.kContinue`) y `FrIconButton.semanticLabel` (`t.lobby.newRoom.back`, `t.lobby.settings`, `t.settings.back`); el desplazamiento es un `timedDrag` sobre el `Scrollable` de `SettingsPage`, hacia abajo y de vuelta.
- Resumen por escena: percentiles por rango más cercano; un frame pasa de 8 o de 16 ms si su build o su raster lo pasa, y también se da el % por fase. Lleva el modo (debug, profile o release), la plataforma y los Hz de la pantalla.
- `test_driver/perf_driver.dart`: `integrationDriver` con `writeResponseData(data, testOutputFilename: 'perf_frames')`, que escribe en `build/perf_frames.json`.

## Archivos

- crear integration_test/perf_test.dart — prueba de rendimiento por escenas con la app real
- crear test_driver/perf_driver.dart — driver de `flutter drive` que escribe `build/perf_frames.json`
- modificar docs/fases.md — cómo correr la prueba de rendimiento
- modificar ios/Podfile.lock — pod `integration_test` (P399)
- modificar test/features/room/data/wind_features_test.dart — solo formato de `dart format`

## Tareas

- [x] T1: Formato de `wind_features_test.dart`
  - files: test/features/room/data/wind_features_test.dart
  - ac: AC4
  - verify: dart format --output=none --set-exit-if-changed lib test
- [x] T2: `ios/Podfile.lock` con el pod `integration_test`
  - files: ios/Podfile.lock
  - ac: AC5
  - verify: test "$(grep -c 'integration_test' ios/Podfile.lock)" -ge 4
- [x] T3: Prueba de rendimiento por escenas y su driver
  - files: integration_test/perf_test.dart, test_driver/perf_driver.dart
  - ac: AC1, AC2, AC4
  - verify: flutter analyze integration_test test_driver && dart format --output=none --set-exit-if-changed lib test integration_test test_driver
- [x] T4: Cómo correr la prueba en `docs/fases.md`
  - files: docs/fases.md
  - ac: AC3
  - verify: grep -q 'perf_driver.dart' docs/fases.md

## Riesgos

- R1: Si cambian los textos de `t.` o los pasos de «Crear frecu», la prueba deja de encontrar un botón — falla con el nombre del botón y la escena, en vez de medir otra cosa.
- R2: El motor entrega los `FrameTiming` en lotes; si el último lote no llega, la última escena quedaría corta — se espera hasta tener el último frame y el resumen dice cuántos frames tiene cada escena.

## Cierre

### Resumen

- `integration_test/perf_test.dart` arranca la app real con `framePolicy = fullyLive` y recorre 8 escenas con nombre: `inicio_reposo`, `onda_crear_frecu`, `paso1_a_paso2`, `volver_a_paso1`, `volver_al_inicio`, `ajustes_entrar`, `ajustes_desplazar` y `ajustes_volver`. Por escena deja en `reportData` y en una tabla de consola el número de frames, p50/p90/p99 de build y raster en ms y el % de frames por encima de 8 y de 16 ms, con el modo, la plataforma y los Hz.
- Si la primera pantalla es el recorrido de la primera vez, lo dice en la consola y en el resultado (`skipped: onboarding`) y termina sin fallar.
- `test_driver/perf_driver.dart` usa `integrationDriver` y escribe `build/perf_frames.json`.
- `docs/fases.md` explica cómo correrla en un teléfono real en modo profile.
- `test/features/room/data/wind_features_test.dart` quedó con `dart format`, y `ios/Podfile.lock` añade solo el pod `integration_test` (P399).
- Verificado en el simulador iPhone Air en debug. Recién instalada, la prueba se salta sin fallar. Con el recorrido marcado como hecho (preferencias escritas con `simctl`), recorre las 8 escenas; `inicio_reposo` da 119–126 frames en 2 s a 60 Hz, y `flutter drive` escribe el JSON.

### Desviaciones

- `flutter analyze` de los archivos nuevos se corrió antes de completar T3, no antes de `specty propose`: la guarda de Specty no deja escribir código con la spec en borrador.

### Decisiones

- Cada escena toma sus `FrameTiming` por número de frame: `PlatformDispatcher.frameData.frameNumber` al empezar y al terminar. Así no se mezclan los lotes que entrega el motor. En el simulador, la cuenta de frames coincide con la duración (A1).
- Un frame pasa de 8 o 16 ms si su build o su raster lo pasa. El JSON también da el % por fase por encima de 16 ms.
- Cada escena dura un tiempo fijo de reloj (su transición más un margen). La espera de cada botón queda fuera de la escena.
- El driver escribe el JSON también si la prueba falla (`writeResponseOnFailure`).
- `flutter test integration_test -d <id>` corre también esta prueba; en un simulador recién instalado se salta.

### Pendientes

- Correrla en modo profile en un teléfono real y medir: es C13 de la épica, en el SM-S948B.
