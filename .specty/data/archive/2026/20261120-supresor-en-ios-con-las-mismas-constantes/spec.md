---
kind: standard
epic: 20261120-supresor-de-viento-que-distingue-la-voz-del
slice: C2
---

# Supresor en iOS con las mismas constantes, depende de C1 (`WindSuppressor` y `stats` en `ios/Runner/AppDelegate.swift`, paso bajo en su `Biquad`, pruebas XCTest en `ios/RunnerTests/RunnerTests.swift`, y la comprobación de constantes de Swift en `wind_suppressor_test.dart`)

## Objetivo

En iPhone, el filtro de viento pasa a ser el mismo supresor que en Android: reconoce el viento y el soplido (grave y sin tono), los baja casi al silencio sin voz y con voz solo recorta lo grave; y el canal `frecu/wind_filter` responde a `stats` para el registro de diagnóstico.

## Fuera de alcance

- Cambiar el algoritmo o sus constantes (C1) o la parte de Dart del diagnóstico (C3).
- `VoiceEq`, el limitador y el procesado de WebRTC (VPIO).
- Añadir archivos al proyecto de Xcode: el supresor va en `AppDelegate.swift`.

## Supuestos

- A1: `audioProcessingProcess` entrega tramos de 10 ms en coma flotante a escala de 16 bits en el canal 0, como ya usa `WindFilter`.
- A2: Una clase `final` con arreglos que se modifican en el sitio no asigna memoria por tramo en el hilo de audio (una estructura copiada a una variable local sí copiaría los arreglos).

## Criterios de aceptación

- AC1: CUANDO se lee `ios/Runner/AppDelegate.swift` ENTONCES `WindSuppressor` tiene las mismas constantes que la réplica en Dart (`static let nombre = valor`).
- AC2: CUANDO la versión Swift procesa una voz armónica de 150 Hz sin viento ENTONCES no la atenúa (ganancia 1, sin viento), y CUANDO procesa ruido grave aleatorio ENTONCES la energía baja al menos 15 dB en los tramos con viento; probado en XCTest (`RunnerTests`).
- AC3: CUANDO el filtro de viento está encendido ENTONCES `stats` devuelve `frames`, `windFrames`, `inEnergy` y `outEnergy` y los pone a cero; apagado, `frames` es 0.
  - test: manual

## Archivos

- modificar ios/Runner/AppDelegate.swift — supresor en Swift, paso bajo en `Biquad`, `stats` en el canal
- modificar ios/RunnerTests/RunnerTests.swift — pruebas XCTest del supresor
- modificar test/features/room/data/wind_suppressor_test.dart — constantes de Swift iguales a las de la réplica

## Tareas

- [x] T1: Prueba de constantes de Swift
  - files: test/features/room/data/wind_suppressor_test.dart
  - ac: AC1
  - verify: flutter test test/features/room/data/wind_suppressor_test.dart
- [x] T2: Supresor en Swift enganchado a la cadena, con `stats` y XCTest
  - files: ios/Runner/AppDelegate.swift, ios/RunnerTests/RunnerTests.swift
  - ac: AC1, AC2, AC3
  - verify: flutter test test/features/room/data/wind_suppressor_test.dart

## Cierre

### Resumen

`WindSuppressor` en Swift (clase `final`, mismas constantes y mismo orden que Kotlin) reemplaza el paso alto fijo en `WindFilter` de iOS, que además responde a `stats`. La prueba de Dart compara sus constantes con la réplica, y `WindSuppressorTests` (XCTest) pasa en el simulador: voz armónica sin atenuar, ruido grave ≥15 dB más bajo y silencio. `flutter build ios --simulator` compila.

### Desviaciones

- El supresor va en su propio archivo, `ios/Runner/WindSuppressor.swift`, registrado en `project.pbxproj`: en `AppDelegate.swift` pasaba de 500 líneas de código. Se corrigió la referencia en el comentario de `WindSuppressor.kt`.
- La prueba de constantes de Swift se hizo junto con el código (T1), porque sin él no pasa.

### Decisiones

- Clase y no estructura, para modificar los arreglos en el sitio sin copias en el hilo de audio.

### Pendientes

- `docs/audio.md` (de C3) dice que el supresor de iOS está en `AppDelegate.swift`; ahora está en `ios/Runner/WindSuppressor.swift`.
- Oírlo en un iPhone real.
