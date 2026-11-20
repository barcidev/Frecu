---
kind: standard
epic: 20261120-supresor-de-viento-que-distingue-la-voz-del
slice: C1
---

# Supresor en Android con su réplica y pruebas (`WindSuppressor.kt` nuevo como clase pura; `WindFilter.kt` lo usa en lugar del paso alto fijo y responde a `stats`; paso bajo en `Biquad` de `VoiceEq.kt`; réplica `test/features/room/data/wind_suppressor_model.dart` y `test/features/room/data/wind_suppressor_test.dart` con señales sintéticas y constantes iguales a las de Kotlin)

## Objetivo

En Android, el filtro de viento deja de ser solo un paso alto fijo a 250 Hz: pasa a ser un supresor que reconoce el viento y el soplido (energía casi toda grave y sin tono) y los baja casi al silencio cuando no hay voz, y que con voz y viento solo recorta lo grave. El algoritmo vive en una clase pura con una réplica en Dart que se prueba con señales sintéticas.

## Fuera de alcance

- iOS (corte C2) y el registro de diagnóstico en Dart (corte C3); aquí solo el método nativo `stats`.
- Cambiar `VoiceEq`, el limitador, el procesado de WebRTC, Opus o el detector de voz de Dart.
- Interfaz o textos nuevos: sigue la preferencia `windFilter`.

## Supuestos

- A1: Tras WebRTC, el viento concentra su energía por debajo de 250 Hz y no tiene tono; la voz tiene tono visible en 500–1500 Hz aunque el viento domine lo grave.
  - impacto: alto
- A2: Los tramos del gancho de captura son de 10 ms, en coma flotante a escala de 16 bits, y `process` y `stats` comparten el candado de `WindFilter` sin cortes audibles.
- A3: No hay pruebas JVM de Kotlin en Gradle; la réplica en Dart con las mismas constantes y el mismo orden de operaciones, más una prueba que lee las constantes de `WindSuppressor.kt`, cubre el algoritmo.

## Criterios de aceptación

- AC1: CUANDO entra una voz sintética armónica (100, 150, 220 o 300 Hz con armónicos que caen 6 dB por octava, a 48 y 16 kHz) sin viento ENTONCES el supresor no la atenúa más de 1 dB respecto al paso alto fijo de 250 Hz.
- AC2: CUANDO entra ruido grave aleatorio sin estructura (blanco filtrado por debajo de 60–200 Hz, con o sin ráfagas) sin voz ENTONCES, asentado, sale al menos 15 dB por debajo del paso alto fijo de 250 Hz y cuenta como viento.
- AC3: CUANDO hay voz armónica con viento 10 dB más fuerte ENTONCES la ganancia general no baja, el paso alto sube y la banda por encima de 1 kHz sale a menos de 1,5 dB de la voz sola.
- AC4: CUANDO se lee `WindSuppressor.kt` ENTONCES sus constantes son las de la réplica en Dart; y CUANDO entra silencio ENTONCES sale silencio sin `NaN`.

## Diseño

El de la épica: `WindSuppressor(sampleRate)` procesa en el sitio un `FloatArray` de un tramo en dos pasadas. Análisis: `lowRatio` (energía quitada por el paso alto base Butterworth 4.º orden a 250 Hz / total) y fuerza del tono (banda 500–1500 Hz, diezmado a ~4 kHz, autocorrelación normalizada en 40 ms para 80–400 Hz, mayor máximo local; 0 bajo −70 dBFS). Voz = tono ≥ 0,55 o en los últimos 150 ms. Viento: rampa de `lowRatio` 0,45→0,65 sin voz y 0,75→0,90 con voz, 0 bajo −60 dBFS, suavizada (ataque 20 ms, liberación 300 ms). Paso alto móvil de 2.º orden a `30·(500/30)^viento` Hz y ganancia `−20 dB·viento` sin voz (baja en 10 ms, sube en 30 ms con voz y 300 ms sin ella). Cuenta tramos, tramos con viento ≥ 0,5 y energía de entrada y salida en ellos. Sin asignar memoria por tramo: historial del tono fijo, desplazado una vez por tramo.

`WindFilter` copia el tramo al arreglo del supresor (si el filtro está encendido), luego `VoiceEq` por muestra, y en `frecu/wind_filter` atiende `stats` (devuelve y pone a cero `frames`, `windFrames`, `inEnergy`, `outEnergy`). `Biquad` gana el paso bajo RBJ.

## Archivos

- crear android/app/src/main/kotlin/com/frecu/frecu/WindSuppressor.kt — algoritmo del supresor en una clase pura
- modificar android/app/src/main/kotlin/com/frecu/frecu/WindFilter.kt — usar el supresor y responder a `stats`
- modificar android/app/src/main/kotlin/com/frecu/frecu/VoiceEq.kt — paso bajo en `Biquad`
- crear test/features/room/data/wind_suppressor_model.dart — réplica en Dart del algoritmo
- crear test/features/room/data/wind_suppressor_test.dart — señales sintéticas y constantes iguales a las de Kotlin

## Tareas

- [x] T1: Réplica en Dart y sus pruebas con señales sintéticas
  - files: test/features/room/data/wind_suppressor_model.dart, test/features/room/data/wind_suppressor_test.dart
  - ac: AC1, AC2, AC3
  - verify: flutter test test/features/room/data/wind_suppressor_test.dart
- [x] T2: Supresor en Kotlin enganchado a la cadena, con `stats` y constantes comprobadas
  - files: android/app/src/main/kotlin/com/frecu/frecu/WindSuppressor.kt, android/app/src/main/kotlin/com/frecu/frecu/WindFilter.kt, android/app/src/main/kotlin/com/frecu/frecu/VoiceEq.kt, test/features/room/data/wind_suppressor_test.dart
  - ac: AC4
  - verify: flutter test test/features/room/data/wind_suppressor_test.dart
- [x] T3: Sin asignar memoria por tramo en `process` (campos en lugar de un `Pair`)
  - files: android/app/src/main/kotlin/com/frecu/frecu/WindSuppressor.kt
  - ac: —
  - verify: flutter test test/features/room/data/wind_suppressor_test.dart
  - type: refactor
- [x] T4: Una variable por línea en la réplica (lint)
  - files: test/features/room/data/wind_suppressor_model.dart
  - ac: —
  - verify: flutter analyze
  - type: refactor

## Riesgos

- R1: La réplica y Kotlin pueden divergir en algo que no sea una constante — mismo orden de operaciones y revisión lado a lado; la prueba en teléfono (C3 da los campos) lo confirma.

## Cierre

### Resumen

`WindSuppressor.kt` reemplaza el paso alto fijo dentro de `WindFilter`: paso alto base a 250 Hz, detección de viento por la parte grave del tramo y la falta de tono (500–1500 Hz, autocorrelación en 40 ms), paso alto móvil hasta 500 Hz y −20 dB sin voz. `WindFilter` responde a `stats`. La réplica en Dart pasa las pruebas con voz armónica (≤1 dB), ruido grave (≥15 dB más bajo) y voz con viento (banda alta a ≤1,5 dB), y la prueba de constantes compara con Kotlin. El APK de depuración compila.

### Desviaciones

- `process` se dividió en `analyze`, `updateVoice`, `updateWind` y `apply` por los límites de largo y complejidad; la energía del tramo queda en campos para no asignar memoria (T3), y la réplica declara una variable por línea por el lint (T4).
- `WindFilter` copia el tramo con `get(i)`/`put(i, …)` por muestra: la copia en bloque con índice de `FloatBuffer` solo existe desde Android 15.

### Decisiones

- Banda del tono a 500–1500 Hz y ventana de 40 ms: con 300–1000 Hz y 20 ms el ruido grave filtrado fingía tono en ~70 % de los tramos.
- Umbral de la parte grave distinto con voz (0,75–0,90) y sin ella (0,45–0,65): la voz grave sola tiene mucha energía bajo 250 Hz.

### Pendientes

- Versión iOS (C2) y campos del registro (C3).
- Oírlo en el teléfono: soplido en Abierto hacia DTX, voz con viento fuerte (con viento ~17 dB sobre la voz el tono se pierde a ratos).
