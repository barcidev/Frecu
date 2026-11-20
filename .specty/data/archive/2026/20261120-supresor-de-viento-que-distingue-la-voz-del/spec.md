---
kind: epic
---

# Supresor de viento que distingue la voz del soplido

## Objetivo

Hoy, en micrófono Abierto, el viento y el soplido sobre el micrófono salen a la frecu como si fueran voz (−5 a −8 dBFS, 20–39 kbps), porque el filtro de viento es solo un paso alto fijo a 250 Hz. Este cambio añade un supresor de viento de un solo micrófono, igual en Android e iOS, que reconoce el viento por rasgos que la voz no tiene (energía casi toda grave y sin tono) y lo baja hasta casi el silencio cuando no hay voz, y que con voz y viento a la vez solo recorta lo grave. Además deja en el registro de diagnóstico cuánto hubo viento y cuánto se atenuó.

## Fuera de alcance

- Cortar o silenciar la pista en Abierto con el detector de voz de Dart (`VoiceActivityDetector`), ni cambiar el indicador de «hablando».
- Supresión con varios micrófonos, aprendizaje automático o cambios en el procesado de WebRTC (eco, ruido, ganancia) o en Opus/DTX.
- Interfaz nueva: sigue colgado de la preferencia `windFilter` (Ajustes › Voz), sin textos nuevos.
- Ajustar las constantes con grabaciones reales: eso se hará con los campos nuevos del registro tras probar en teléfonos.
- La ecualización (`VoiceEq`) y el limitador, que siguen igual y siempre activos.

## Supuestos

- A1: Tras el procesado de WebRTC, el viento y el soplido concentran la mayor parte de su energía por debajo de 250 Hz y apenas tienen tono entre 80 y 400 Hz; la voz tiene tono (armónicos periódicos) visible en la banda de 500–1500 Hz aunque el viento domine lo grave.
  - impacto: alto
- A2: Los ganchos de captura de flutter_webrtc 1.6.3 entregan tramos de 10 ms en coma flotante a escala de 16 bits (como ya usa `WindFilter`), en el hilo de audio, y una llamada por el canal puede leer contadores con el mismo candado sin cortes audibles.
- A3: Con el soplido bajado ~20 dB más el paso alto subido, el nivel queda lo bastante bajo para que Opus entre en DTX; no se puede comprobar sin teléfono.
  - impacto: alto
- A4: El proyecto no tiene pruebas unitarias de Kotlin (Gradle sin dependencias de prueba) y las de Swift (`RunnerTests`) solo corren con `xcodebuild test`. Por eso el algoritmo se prueba con una réplica en Dart con las mismas constantes, y una prueba comprueba que las constantes de Kotlin y Swift coinciden con las de la réplica.

## Criterios de aceptación

- AC1: CUANDO entra una voz sintética armónica (tono de 100, 150, 220 o 300 Hz con armónicos que caen 6 dB por octava, a 48 y 16 kHz) sin viento ENTONCES el supresor no la atenúa más de 1 dB respecto al paso alto fijo de 250 Hz de antes.
- AC2: CUANDO entra ruido grave aleatorio sin estructura (ruido blanco filtrado por debajo de 60–200 Hz, con o sin ráfagas) y sin voz ENTONCES, ya asentado, sale al menos 15 dB por debajo de lo que dejaba pasar el paso alto fijo de 250 Hz, y la réplica lo cuenta como viento.
- AC3: CUANDO hay voz armónica con viento 10 dB más fuerte que ella ENTONCES la atenuación general no se aplica mientras hay tono, el paso alto sube y la banda de la voz por encima de 1 kHz sale a menos de 1,5 dB de la de la voz sola.
- AC4: CUANDO se leen `WindSuppressor.kt` y `AppDelegate.swift` ENTONCES tienen las mismas constantes del supresor que la réplica en Dart, y el silencio sale como silencio (sin `NaN`).
- AC5: CUANDO el filtro de viento está encendido y el registro de diagnóstico activo ENTONCES cada muestra lleva `wind=` (porcentaje de tramos de 10 ms con viento desde la muestra anterior) y, si hubo viento, `windAttDb=` (cuánto bajó la energía en esos tramos, en dB); con el filtro apagado o sin parte nativa no aparecen.
- AC6: CUANDO se sopla sobre el micrófono del teléfono en Abierto sin hablar ENTONCES `txKbps` baja hacia el DTX y `wind` sube; CUANDO se habla con viento ENTONCES la voz se entiende.
  - test: manual

## Diseño

Clase pura `WindSuppressor` (Kotlin en su propio archivo; Swift, clase `final` en `AppDelegate.swift` para no tocar el proyecto de Xcode) que procesa en el sitio cada tramo de 10 ms, en este orden dentro de la cadena: supresor (que incluye el paso alto base de 250 Hz) → `VoiceEq` → limitador. Con `windFilter` apagado no corre nada del supresor, como antes con el paso alto.

Por tramo, dos pasadas sin asignar memoria:

1. Análisis sobre la entrada:
   - `lowRatio` = 1 − energía tras el paso alto base (Butterworth 4.º orden, 250 Hz) / energía total: la parte grave del tramo. Se reutiliza el mismo paso alto que ya se aplicaba.
   - Tono: la entrada pasa por una banda de 500–1500 Hz (dos biquads paso alto y dos paso bajo, Butterworth), se diezma a ~4 kHz (factor `round(fs/4000)`) en un historial fijo, y se calcula la autocorrelación normalizada en una ventana de 40 ms para retardos de 80–400 Hz. La fuerza del tono es el mayor máximo local (un pico interior, no el borde, para que el ruido muy grave no cuente). Si la banda está por debajo de −70 dBFS, el tono vale 0. Se usa la banda de 500–1500 Hz y no la de 80–400 Hz porque ahí el viento domina y el ruido grave filtrado finge periodicidad; los armónicos de la voz en esa banda repiten el periodo de la fundamental.
   - Voz = tono ≥ 0,55 en este tramo o en los últimos 150 ms.
2. Decisión y aplicación:
   - Objetivo de viento: rampa lineal de `lowRatio` entre 0,45 y 0,65 sin voz, y entre 0,75 y 0,90 con voz (con voz hace falta que el grave domine mucho más, para no subir el paso alto con una voz grave sola); 0 si el tramo está por debajo de −60 dBFS. Se suaviza por tramo: ataque 20 ms, liberación 300 ms.
   - Paso alto móvil de 2.º orden, en serie tras el base, con corte `30 · (500/30)^viento` Hz: transparente sin viento (30 Hz) y a 500 Hz con viento pleno. Se resintoniza por tramo conservando el estado (sin clics).
   - Ganancia: sin voz, objetivo `−20 dB · viento`; con voz, 0 dB. Se suaviza por muestra: baja con 10 ms, sube con 30 ms si hay voz y con 300 ms si no.
   - Estadística: tramos totales y tramos con viento ≥ 0,5, y la energía de entrada y salida en estos últimos.

Diagnóstico: el canal `frecu/wind_filter` gana el método `stats`, que devuelve y pone a cero `frames`, `windFrames`, `inEnergy` y `outEnergy`. `WindFilterDataSource.stats()` los convierte en `wind` (porcentaje entero) y `windAttDb` (10·log10(entrada/salida), solo si hubo viento) y devuelve un mapa vacío si no hay tramos, el filtro está apagado o falla el canal. `DiagnosticSampler` los lee en cada lectura y los añade a la muestra, como `micDev` y `outDev`.

Coste: ~42 retardos × 160 muestras de autocorrelación (~13 000 multiplicaciones) y 7 biquads por muestra; a 48 kHz, menos de 2 M operaciones por segundo.

Pruebas: réplica en Dart (`test/features/room/data/wind_suppressor_model.dart`) con las mismas constantes y operaciones, probada con señales sintéticas (AC1–AC3) en `flutter test`; la misma prueba lee las constantes de Kotlin y Swift (AC4). Se añaden también pruebas XCTest equivalentes en `RunnerTests` para la versión Swift, que se corren con `xcodebuild test` si el simulador está disponible.

## Cortes

- C1: Supresor en Android con su réplica y pruebas (`WindSuppressor.kt` nuevo como clase pura; `WindFilter.kt` lo usa en lugar del paso alto fijo y responde a `stats`; paso bajo en `Biquad` de `VoiceEq.kt`; réplica `test/features/room/data/wind_suppressor_model.dart` y `test/features/room/data/wind_suppressor_test.dart` con señales sintéticas y constantes iguales a las de Kotlin)
  - ac: AC1, AC2, AC3, AC4
- C2: Supresor en iOS con las mismas constantes, depende de C1 (`WindSuppressor` y `stats` en `ios/Runner/AppDelegate.swift`, paso bajo en su `Biquad`, pruebas XCTest en `ios/RunnerTests/RunnerTests.swift`, y la comprobación de constantes de Swift en `wind_suppressor_test.dart`)
  - ac: AC4
  - depends: C1
- C3: Viento en el registro de diagnóstico y documentación (`stats` en `wind_filter_datasource.dart` con su prueba, campos `wind` y `windAttDb` en `diagnostic_sampler_provider.dart`, y `docs/audio.md`)
  - ac: AC5, AC6

## Riesgos

- R1: Con viento mucho más fuerte que la voz (≈17 dB), el tono se pierde en parte de los tramos y la ganancia general baja a ratos (en la réplica, −1 a −5 dB en la banda alta) — ataque de 10 ms y subida de 30 ms al volver el tono; se mide con `wind`/`windAttDb` y se ajusta en el teléfono.
- R2: Un soplido de banda muy ancha (poco grave) apenas se detecta (`lowRatio` < 0,45) — queda medido en el registro; no se convierte en una puerta de voz general para no comerse consonantes sordas.
- R3: Las consonantes sordas al empezar a hablar con viento salen atenuadas hasta que aparece el tono (~10–40 ms) — sin anticipación posible sin añadir latencia.
- R4: Tres implementaciones del mismo algoritmo pueden divergir — la prueba de constantes y la réplica con el mismo orden de operaciones; XCTest para Swift.

## Cierre

### Resumen

El filtro de viento es ahora un supresor de un solo micrófono, igual en Android (`WindSuppressor.kt`) e iOS (`ios/Runner/WindSuppressor.swift`): detecta el viento por la parte grave del tramo y la falta de tono en 500–1500 Hz, sube un paso alto móvil de 30 a 500 Hz y, sin voz, baja la ganancia hasta −20 dB. El registro de diagnóstico lleva `wind` y `windAttDb`. La réplica en Dart y XCTest lo prueban con señales sintéticas; `flutter analyze`, `flutter test` y las compilaciones de Android e iOS pasan.

### Desviaciones

- El supresor de iOS va en `ios/Runner/WindSuppressor.swift` (registrado en Xcode) y no en `AppDelegate.swift`, por el límite de 500 líneas.
- Se partió en épica de tres cortes por tocar tres módulos.

### Decisiones

- Tono en 500–1500 Hz con ventana de 40 ms y umbral 0,55: con 300–1000 Hz y 20 ms el ruido grave fingía tono.
- Umbral de la parte grave distinto con voz (0,75–0,90) y sin ella (0,45–0,65).
- La conversión de la estadística vive en Dart; lo nativo solo cuenta.

### Pendientes

- Probar en teléfonos: soplido sin voz hacia DTX en Abierto, voz con viento fuerte, moto, y un iPhone real.
- `docs/audio.md` dice que el supresor de iOS está en `AppDelegate.swift`.
