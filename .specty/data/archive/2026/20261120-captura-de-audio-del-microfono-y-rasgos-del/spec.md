---
kind: standard
---

# Captura de audio del micrófono y rasgos del supresor de viento para calibrarlo

## Objetivo

En Android, el supresor de viento casi no detecta el soplido directo al micrófono (Samsung SM-S948B: `wind` 0–63 %). Para calibrarlo con datos reales, una compilación debug puede grabar 60 s del micrófono a WAV cuando se le pide por archivo, y cada muestra de `frecu-diagnostico.log` lleva estadísticas de los rasgos que mide el supresor y dos rasgos nuevos de banda ancha. No cambia la decisión del supresor.

## Fuera de alcance

- Cambiar umbrales o la decisión del supresor de viento (`WindSuppressor`), ni en Android ni en iOS.
- Captura y rasgos en iOS: `ios/` no se toca; su canal responde `notImplemented` a `captureEvent` y la app lo trata como «sin evento».
- Planitud espectral con FFT: se usan rasgos sin FFT (energía por encima de 2 kHz y tasa de cruces por cero).
- Interfaz para pedir o compartir la captura: se pide y se baja con `adb`.

## Supuestos

- A1: `adb shell run-as com.frecu.frecu …` solo funciona con la app debuggable; la captura exige además que la app sea debuggable (`ApplicationInfo.FLAG_DEBUGGABLE`), así que en release nadie puede activarla.
  - impacto: alto
- A2: los tramos que da WebRTC al procesador externo son de 10 ms, en coma flotante a escala de 16 bits, mono (banda completa), como asume `WindFilter`.
- A3: la frecu engancha la cadena con `setEnabled` al arrancar la voz (`RoomWindFilter`), también con el viento apagado; ese es el momento de «entrar a una frecu».
- A4: los rasgos dependen del análisis del supresor (tono, voz), así que solo se registran con el filtro de viento encendido, como `wind` y `windAttDb`.
- A5: la frecuencia máxima del procesador es 48 kHz; el búfer de 60 s se reserva para 48 kHz.

## Criterios de aceptación

- AC1: CUANDO la app es debuggable, existe `files/wind-capture-request` y se entra a una frecu ENTONCES se borra la petición y se graban 60 s del micrófono en `files/wind-capture.wav` (después del procesado de WebRTC, antes del supresor y de `VoiceEq`) y la salida final alineada en `files/wind-capture-out.wav`, ambos PCM 16 bits mono a la frecuencia del procesador.
  - test: manual
- AC2: CUANDO la captura empieza y cuando termina ENTONCES `frecu-diagnostico.log` lleva `event wind_capture state=start rate=… frames=…` y `event wind_capture state=done rate=… frames=…` (o `state=failed` si no pudo escribir).
- AC3: CUANDO `stats` trae histogramas de rasgos ENTONCES la muestra lleva `lowMed`, `lowP90` (porcentaje de energía bajo 250 Hz), `pitchMed`, `pitchP90` (correlación de tono ×100), `voiced` (porcentaje de tramos con voz), `inDbMed`, `inDbMax` (nivel de entrada en dBFS), `hfMed`, `hfP90` (porcentaje de energía sobre 2 kHz) y `zcrMed`, `zcrP90` (porcentaje de cruces por cero); sin tramos, nada.
- AC4: CUANDO se mide ruido blanco ENTONCES la réplica da energía sobre 2 kHz y cruces por cero altos; CUANDO se mide ruido grave o una voz sintética de 150 Hz ENTONCES ambos son bajos; Kotlin usa las mismas constantes que la réplica.
- AC5: CUANDO la app no es debuggable o no existe la petición ENTONCES no se reserva búfer ni se graba nada.
  - test: manual

## Diseño

- Gating: petición por archivo **y** app debuggable. Es lo más simple y seguro: no depende de `BuildConfig`, no hay interfaz, y en release `run-as` no existe y la comprobación de `FLAG_DEBUGGABLE` lo cierra igual. La petición se borra al armar, para no repetir la captura si la app se cierra a medias.
- `WindCapture.kt`: al armarse (en `setEnabled`, fuera del hilo de audio) reserva dos `ShortArray` de 60 s a 48 kHz y un ejecutor de un hilo. En `process` copia cada tramo (sin asignar memoria); al llegar a 60 s deja de grabar y manda escribir los dos WAV al ejecutor. Si cambia la frecuencia en medio, vuelve a empezar. Los eventos (`start`, `done`/`failed`) quedan como banderas y el canal los entrega con `captureEvent`; el muestreador de diagnóstico los escribe en el registro.
- `WindFeatures.kt`: mide en el tramo crudo (antes del supresor) la energía tras un paso alto de 4.º orden a 2 kHz entre la total y los cruces por cero, y acumula histogramas fijos (0–100 % y −120–0 dBFS) de `lowRatio`, tono, energía alta, cruces y nivel, más el máximo de nivel y los tramos con voz que expone `WindSuppressor`. `stats` los entrega y los pone a cero; `WindFilterDataSource` calcula mediana y p90 en Dart (probado).
- Réplica Dart `WindFeaturesModel` del cálculo por tramo, con prueba de constantes contra Kotlin.

## Archivos

- crear android/app/src/main/kotlin/com/frecu/frecu/WindCapture.kt — captura WAV preasignada y escritura fuera del hilo de audio
- crear android/app/src/main/kotlin/com/frecu/frecu/WindFeatures.kt — rasgos por tramo e histogramas
- modificar android/app/src/main/kotlin/com/frecu/frecu/WindFilter.kt — enganchar captura y rasgos, `stats` con histogramas, `captureEvent`
- modificar android/app/src/main/kotlin/com/frecu/frecu/WindSuppressor.kt — exponer `lowRatio`, nivel, tono y voz del último tramo
- modificar android/app/src/main/kotlin/com/frecu/frecu/MainActivity.kt — pasar el contexto a `WindFilter.install`
- modificar lib/features/room/data/datasources/wind_filter_datasource.dart — campos de rasgos y `captureEvent`
- modificar lib/features/room/presentation/providers/diagnostic_sampler_provider.dart — registrar `wind_capture`
- modificar test/features/room/data/wind_filter_datasource_test.dart — pruebas de rasgos y eventos
- modificar test/features/room/presentation/diagnostic_sampler_test.dart — formato de la muestra con rasgos
- crear test/features/room/data/wind_features_model.dart — réplica de los rasgos
- crear test/features/room/data/wind_features_test.dart — pruebas de la réplica y constantes
- modificar docs/audio.md — documentar captura y campos

## Tareas

- [x] T1: Rasgos nativos y en el registro
  - files: android/app/src/main/kotlin/com/frecu/frecu/WindFeatures.kt, android/app/src/main/kotlin/com/frecu/frecu/WindSuppressor.kt, android/app/src/main/kotlin/com/frecu/frecu/WindFilter.kt, lib/features/room/data/datasources/wind_filter_datasource.dart, test/features/room/data/wind_filter_datasource_test.dart, test/features/room/presentation/diagnostic_sampler_test.dart, test/features/room/data/wind_features_model.dart, test/features/room/data/wind_features_test.dart
  - ac: AC3, AC4
  - verify: flutter test test/features/room
- [x] T2: Captura WAV por petición y eventos en el registro
  - files: android/app/src/main/kotlin/com/frecu/frecu/WindCapture.kt, android/app/src/main/kotlin/com/frecu/frecu/WindFilter.kt, android/app/src/main/kotlin/com/frecu/frecu/MainActivity.kt, lib/features/room/data/datasources/wind_filter_datasource.dart, lib/features/room/presentation/providers/diagnostic_sampler_provider.dart, test/features/room/data/wind_filter_datasource_test.dart, docs/audio.md
  - ac: AC1, AC2, AC5
  - verify: flutter test test/features/room

## Riesgos

- R1: 11,5 MB de búfer en debug — solo se reserva al pedir la captura, y se suelta al escribir.
- R2: si se sale de la frecu antes de 60 s, la captura queda a medias y sigue en la próxima frecu; el evento `done` se registra solo con una frecu abierta — se documenta en docs/audio.md.

## Cierre

### Resumen

- Android mide rasgos del micrófono para calibrar el supresor de viento (`WindFeatures.kt`) y cada muestra de `frecu-diagnostico.log` lleva `lowMed`, `lowP90`, `pitchMed`, `pitchP90`, `voiced`, `inDbMed`, `inDbMax`, `hfMed`, `hfP90`, `zcrMed` y `zcrP90` (con el filtro de viento encendido).
- Captura de depuración (`WindCapture.kt`): con la app debuggable y `files/wind-capture-request`, al entrar a una frecu graba 60 s en `files/wind-capture.wav` (tras WebRTC, antes del supresor) y `files/wind-capture-out.wav` (salida final), PCM 16 bits mono; eventos `wind_capture state=start|done|failed rate=… frames=…`.
- Verificado: `flutter analyze`, `flutter test` completo (1708) y `flutter build apk --debug`.

### Desviaciones

- `process` de `WindFilter` se partió en `keepRaw` y `suppress` por el límite de complejidad.

### Decisiones

- Gating doble: petición por archivo y `FLAG_DEBUGGABLE`; sin `BuildConfig` ni interfaz.
- Rasgos sin FFT: energía sobre 2 kHz y cruces por cero en vez de planitud espectral. Ratios y correlación en porcentaje entero, porque el registro da los decimales con una cifra.
- Los histogramas viajan por el canal y la mediana/p90 se calcula en Dart, donde se prueba.

### Pendientes

- Probar la captura y los rasgos en el Samsung SM-S948B con soplido y voz, y calibrar el supresor con esos datos.
- iOS no tiene captura ni rasgos.
