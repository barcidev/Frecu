---
kind: standard
---

# Supresor de viento calibrado con la grabación real: decide por tono, no por graves

## Objetivo

El supresor de viento casi no actuaba con el soplido real (la salida bajaba 0,5–1,5 dB) porque decidía por `lowRatio` y WebRTC ya quita los graves: el soplido llega con 2–7 % de energía bajo 250 Hz y la voz con 15–22 %. La grabación del Samsung SM-S948B (60 s, 48 kHz, después de WebRTC) muestra que el tono sí los separa. La ganancia pasa a bajar por una compuerta de voz: sonido fuerte sin tono sostenido baja hasta −20 dB; la voz pasa entera.

## Fuera de alcance

- Cambiar el detector de tono (banda 500–1500 Hz, 40 ms, 80–400 Hz, umbral 0,55), el paso alto base de 250 Hz, la ecualización o el limitador.
- Cambiar la captura WAV, el canal `frecu/wind_filter` o los nombres de los campos del registro.
- Probar en teléfonos reales (queda pendiente).
- Incluir la grabación en el repo: las pruebas usan señales sintéticas.

## Supuestos

- A1: La grabación del Samsung representa el soplido y la voz que llegan al supresor en Android; en iOS (VPIO) se asume parecido hasta medirlo.
  - impacto: alto
- A2: Atenuar cualquier sonido fuerte sin tono (no solo viento: golpes, música sin voz, motor) es aceptable en una app de voz; con micrófono abierto incluso ayuda a que baje a DTX.
- A3: El paso alto móvil por `lowRatio` sigue sirviendo para viento grave real que WebRTC no quite (motos, ráfagas fuertes) y no estorba: con la grabación no se mueve. Se conserva solo para el paso alto.

## Criterios de aceptación

- AC1: CUANDO hay voz (al menos 3 de las últimas 5 ventanas de 10 ms con tono ≥ 0,55) ENTONCES la ganancia vuelve a plena con una constante de 10 ms y se mantiene 250 ms después de la última vez que se cumplió; ventanas con tono sueltas (1 o 2 de 5) no cuentan como voz.
- AC2: CUANDO no hay voz y el tramo supera −45 dBFS ENTONCES la ganancia baja hasta −20 dB (ataque 20 ms, liberación 300 ms de la compuerta; 10 ms al bajar la ganancia, 300 ms al subir sin voz), y `lowRatio` ya no influye en la ganancia, solo en el paso alto móvil.
- AC3: CUANDO entra ruido de banda 500–2000 Hz sin tono (soplido sintético) ENTONCES al menos el 75 % de los tramos queda con la ganancia bajada y la salida es al menos 12 dB más baja que la entrada; CUANDO entra un tono armónico de 150 Hz (voz sintética) ENTONCES como mucho el 3 % de los tramos queda bajado y pierde menos de 1 dB frente al paso alto fijo.
- AC4: CUANDO se leen `WindSuppressor.kt` y `WindSuppressor.swift` ENTONCES tienen las mismas constantes que la réplica en Dart, incluidas las nuevas (`voiceWindowFrames`, `voiceMinFrames`, `gateLevelDb`).
- AC5: CUANDO se pasa la grabación real por la réplica ENTONCES el soplido queda bajado ≥ 75 % del tiempo (sobre −45 dBFS) y ≥ 12 dB más bajo, y la voz bajada ≤ 3 % y < 1 dB. Las cifras quedan en `docs/audio.md`.
  - test: manual
- AC6: CUANDO el filtro está encendido ENTONCES el registro sigue llevando `wind`, `windAttDb`, `voiced` y los demás rasgos, con `wind` como porcentaje de tramos con la compuerta cerrada (≥ 0,5) y `voiced` según la regla de 3 de 5.

## Diseño

- Voz: un registro de 5 bits con los últimos tramos de tono ≥ `VOICED_CORR`; si hay al menos `VOICE_MIN_FRAMES` (3) de `VOICE_WINDOW_FRAMES` (5), la espera vuelve a `VOICE_HOLD_S`.
- Compuerta (`gate`, 0–1): objetivo 1 sin voz y con nivel ≥ `GATE_LEVEL_DB`, si no 0; suavizada con `WIND_ATTACK_S`/`WIND_RELEASE_S`. La ganancia sin voz va a `−MAX_ATT_DB·gate`; con voz a 0 dB con `GAIN_UP_VOICE_S`.
- `wind` (por `lowRatio`) solo mueve el paso alto móvil, como antes. La estadística (`windFrames`, `inEnergy`, `outEnergy`) cuenta los tramos con `gate ≥ WIND_ON_AMOUNT`.
- Calibración con la réplica sobre la grabación (bajada = ganancia < −3 dB, tramos sobre −45 dBFS):
  - Espera 150 ms (la propuesta inicial): soplido 92,6 %, voz 5,2 % (falla la meta de 3 %: los cortes caen en consonantes y transiciones con tono < 0,55 que duran más de 150 ms). Con 200 ms la voz queda en 2,8 %; con 250 ms en 1,1 % sin perder soplido; con 300 ms en 0,3 % pero la voz con soplido se atenúa menos. Se elige 250 ms.
  - 2 de 5 en vez de 3 de 5 baja el soplido a 75–82 %. El umbral de nivel entre −40 y −55 dBFS apenas cambia nada; queda en −45.
  - `GAIN_UP_VOICE_S` 30 → 10 ms: la pérdida media en los primeros 100 ms de cada palabra baja de 0,70 a 0,18 dB (peor 2,5 → 0,8 dB) y la vuelta a −1 dB tarda 20–40 ms.
  - Resultado con las constantes finales: soplido bajado 92,6 %, salida 13,6 dB bajo la entrada; voz bajada 1,1 %, salida 0,88 dB bajo la entrada (0,84 dB son del paso alto fijo de 250 Hz; el supresor añade 0,04 dB); voz con soplido bajada 32,9 %, 3,1 dB.

## Archivos

- modificar android/app/src/main/kotlin/com/frecu/frecu/WindSuppressor.kt — regla de 3 de 5, compuerta por nivel, nuevas constantes
- modificar ios/Runner/WindSuppressor.swift — el mismo cambio en iOS
- modificar ios/RunnerTests/RunnerTests.swift — pruebas XCTest del soplido sin tono y la voz
- modificar test/features/room/data/wind_suppressor_model.dart — el mismo cambio en la réplica
- modificar test/features/room/data/wind_suppressor_test.dart — pruebas de la regla y de las señales sintéticas
- modificar docs/audio.md — nueva regla, cifras de la grabación y significado de los campos

## Tareas

- [x] T1: Réplica en Dart y sus pruebas con la nueva regla
  - files: test/features/room/data/wind_suppressor_model.dart, test/features/room/data/wind_suppressor_test.dart
  - ac: AC1, AC2, AC3
  - verify: flutter test test/features/room/data/wind_suppressor_test.dart
- [x] T2: Supresor nativo en Kotlin y Swift con las mismas constantes, y XCTest
  - files: android/app/src/main/kotlin/com/frecu/frecu/WindSuppressor.kt, ios/Runner/WindSuppressor.swift, ios/RunnerTests/RunnerTests.swift
  - ac: AC4, AC6
  - verify: flutter test test/features/room/data/wind_suppressor_test.dart
- [x] T3: Documentar la regla y las cifras contra la grabación
  - files: docs/audio.md
  - ac: AC5, AC6
  - verify: flutter analyze

## Riesgos

- R1: La compuerta puede cortar el inicio de palabras sin tono (fricativas como «s», «f») o voces muy roncas — mitigación: vuelta a ganancia plena en 10 ms, espera de 250 ms y pérdida medida de 0,18 dB de media en los primeros 100 ms; falta oírlo en teléfonos.
- R2: Ruidos con tono (sirenas, motores con armónicos) cuentan como voz y no se atenúan — mitigación: fuera de alcance; el paso alto móvil sigue para el viento grave.

## Cierre

### Resumen

El supresor de viento (Kotlin, Swift y la réplica en Dart, mismas constantes) baja la ganancia con una compuerta de voz: hay voz si al menos 3 de las últimas 5 ventanas tienen tono ≥ 0,55, y dura 250 ms; sin voz, en un tramo sin tono y sobre −45 dBFS, la compuerta se cierra (ataque 20 ms, liberación 300 ms) y la ganancia baja hasta −20 dB; con voz se abre de golpe y la ganancia vuelve con 10 ms. `lowRatio` solo mueve el paso alto móvil. Contra la grabación del Samsung (réplica en Dart): soplido bajado el 92,4 % del tiempo y 13,1 dB más bajo; voz bajada el 0,4 % y 0,87 dB más baja (0,84 dB son del paso alto base); voz con soplido bajada el 32,7 % y 3,1 dB. Verificado: `flutter analyze`, `flutter test` (1720), APK debug, iOS simulador y las 5 pruebas XCTest del supresor.

### Desviaciones

- La espera de voz es de 250 ms y no de 150 ms: con 150 ms la voz quedaba bajada el 5,2 % (meta ≤ 3 %).
- La compuerta no se cierra en un tramo con tono y se abre de golpe con voz (no estaba en el plan): baja la pérdida media en el inicio de palabra de 0,18 a 0,08 dB, deja la voz bajada en 0,4 % (antes 1,1 %) y evita que la estadística cuente como atenuados los primeros tramos de voz. Cuesta 0,5 dB de atenuación en el soplido (13,6 → 13,1 dB).
- Kotlin y Swift cambiaron en T1 (ampliación de alcance), porque la prueba de constantes de T1 los compara con la réplica.

### Decisiones

- La compuerta usa el ataque y la liberación del viento de antes (`WIND_ATTACK_S`, `WIND_RELEASE_S`) y `WIND_ON_AMOUNT` para la estadística; no hay constantes nuevas para eso.
- `lowRatio` se conserva para el paso alto móvil, para el viento grave que WebRTC no quite.
- El umbral de −45 dBFS se queda: entre −40 y −55 los resultados casi no cambian.
- `wind=` del registro pasa a ser el porcentaje de tramos con la compuerta cerrada; `voiced`, el de tramos con voz según la regla de 3 de 5.

### Pendientes

- Probar en teléfonos reales: palabras que empiezan sin tono (fricativas) dentro del viento pierden ~140 ms; soplido a DTX en Abierto; voz con viento en moto; comprobar iOS (VPIO) con una captura.
