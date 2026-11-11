---
kind: standard
epic: 20261111-ecualizar-el-audio-compartido-con-firma-tipo
slice: C2
---

# Ecualizador y `AudioTrack` propio en Android (`ShareAudioEq.kt` con los biquads de `VoiceEq.kt`, `ShareAudioPlayer.kt` con `AudioTrackSink` y la fábrica silenciada, `ShareAudioReceiver.kt`, `FrecuShareAudio.kt`, y su parte de `docs/audio.md`)

## Objetivo

En Android, quien oye el audio que comparte otra persona lo oye ecualizado con la curva tipo Bose que Dart ya envía por `setTone` (C1): la de su salida real (altavoz del teléfono o audífonos), con un limitador suave estéreo y sin clics al cambiar de salida o de volumen. Para poder procesarlo en estéreo, el audio deja de sonar por la fábrica de recepción y sale por un `AudioTrack` propio.

## Fuera de alcance

- iOS (`ShareAudioReceiver.swift`, `AppDelegate.swift`): es el corte C3.
- La curva, el loudness y cuándo se envía `setTone` (Dart, C1): no cambian.
- La ecualización y el limitador de la voz: `VoiceEq` se reorganiza para compartir `Biquad` y `SoftLimiter`, con la misma curva y los mismos valores.
- El envío del audio compartido (captura, fábrica de envío, Opus, SDP).
- Medir la curva en teléfonos: queda como prueba manual en el Samsung.

## Supuestos

- A1: Ningún gancho de la fábrica de recepción cambia lo que suena en estéreo (visto con `javap` en libwebrtc 150.7871.04): un `AudioTrackSink` en la pista recibida (`org.webrtc.AudioTrack.addSink`, `onData(buffer, bitsPerSample, sampleRate, channels, frames, timestamp)`) recibe los tramos decodificados en PCM 16 bits intercalado antes de la ganancia de salida de la pista; con `JavaAudioDeviceModule.setSpeakerMute(true)` el hilo de reproducción de la fábrica sigue llamando a `nativeGetPlayoutData` (solo vacía el búfer antes de escribirlo), así que el sumidero sigue recibiendo tramos a su ritmo. Verificar en el Samsung que suena una sola vez, en estéreo, sin cortes ni eco.
  - impacto: alto
- A2: El sumidero corre en el hilo de reproducción de la fábrica, que marca el ritmo real (10 ms por tramo). Procesar el tramo ahí (cinco biquads por canal y el limitador, unas decenas de microsegundos) y escribirlo con `WRITE_NON_BLOCKING` no lo bloquea; el búfer del `AudioTrack` propio (4 veces el mínimo) hace de cola corta: si se llena, se descarta el resto del tramo.
  - impacto: alto
- A3: La salida real es la `routedDevice` del `AudioTrack` propio, leída con `addOnRoutingChangedListener` (Android 7+, el mínimo de la app es 24): `TYPE_BUILTIN_SPEAKER`, `TYPE_BUILTIN_SPEAKER_SAFE`, `TYPE_BUILTIN_EARPIECE` o aún desconocida → `builtIn`; cualquier otra → `headphones`.
- A4: La pista recibida se queda con volumen 1 (su ganancia va después del sumidero y no llegaría al audio propio): `setVolume` se aplica con `AudioTrack.setVolume` del propio, después del limitador.

## Criterios de aceptación

- AC5: CUANDO se oye el audio compartido en Android ENTONCES suena una sola vez, en estéreo, por el `AudioTrack` propio con la curva de su salida real y el limitador, y el volumen propio sigue funcionando (incluida la bajada al 25 %).
  - test: manual
- AC6: CUANDO en Android se cambia de altavoz a audífonos (o al revés) o se mueve el volumen ENTONCES la curva cambia sin clics.
  - test: manual

## Diseño

- **`VoiceEq.kt`.** `Biquad` pasa a tener sus coeficientes mutables y `tune(filter, hz, sampleRate, q, db)`, que recalcula los coeficientes RBJ conservando el estado; gana `lowShelf` y `highShelf` (recetario RBJ con Q) y una fábrica por tipo (`of(filter, …)`), además de `highPass` y `peaking`, que no cambian. `enum BiquadFilter { HIGH_PASS, LOW_SHELF, PEAKING, HIGH_SHELF }`. El limitador pasa a `SoftLimiter(sampleRate, fullScale, thresholdDb, ceilingDb)` con `gain(level)` (envolvente de pico, ataque 1 ms y liberación 80 ms) y `fold(sample)` (`tanh` hacia el techo); `VoiceEq` lo usa con sus valores (−3 / −0,3 dBFS a ±32768) y da las mismas muestras que antes.
- **`ShareAudioEq.kt`.** `ShareTone(preGainDb, bands: List<ShareBand(filter, hz, q, db)>)` con `ShareTone.parse(Any?)` desde el mapa del canal. `ShareAudioEq.setTone(builtIn, headphones)` (con lock) y `setHeadphones(Boolean)` (volátil). `process(frames: FloatArray, count, sampleRate)` trabaja en estéreo intercalado (±1): al empezar cada tramo toma la curva de la salida; la primera curva (o un cambio de filtros o de frecuencia de muestreo) se aplica sin transición; si no, acerca cada parámetro al objetivo con una constante de 50 ms (dB y Q en lineal, Hz en logarítmico, pre-ganancia en dB) y re-sintoniza los biquads solo si se movieron. Después: pre-ganancia → biquads por canal → `SoftLimiter` enlazado (pico de los dos canales, −3 / −1 dBFS a ±1). Sin curva, solo el limitador.
- **`ShareAudioPlayer.kt`** (`AudioTrackSink`). En `onData` (solo 16 bits) convierte a coma flotante estéreo (mono se duplica; con más canales, los dos primeros), lo pasa por su `ShareAudioEq` y lo escribe con `WRITE_NON_BLOCKING` en un `android.media.AudioTrack` propio (`ENCODING_PCM_FLOAT`, estéreo, la frecuencia del tramo, `USAGE_MEDIA` / `CONTENT_TYPE_MUSIC`, búfer de 4 veces el mínimo). Arranca `play()` con 40 ms escritos y se recrea si cambia la frecuencia. La salida se lee con `addOnRoutingChangedListener` en el hilo principal. `setVolume` y `release` usan el mismo lock que `onData`; tras `release` no escribe más.
- **`ShareAudioReceiver.kt`.** Silencia la fábrica con `setSpeakerMute(true)` al crearla. En `onTrack` crea un `ShareAudioPlayer` por enlace, le pasa la última curva y el volumen, y lo engancha con `addSink`; la pista no recibe `setVolume`. `setVolume` va a los reproductores y `setTone` a sus ecualizadores. Al cerrar un enlace quita el sumidero (`removeSink`) y suelta el reproductor antes de `dispose`.
- **`FrecuShareAudio.kt`.** `setTone {builtIn, headphones}` → `receiver.setTone(ShareTone.parse(…), ShareTone.parse(…))`; responde `null`, o error `tone` si un mapa no se entiende.
- **Docs.** `docs/audio.md` describe la cadena de quien oye en Android; `docs/plataforma.md` corrige la recepción en estéreo (sale por el `AudioTrack` propio, el volumen ya no es la ganancia de la pista) y añade `setTone` al contrato del canal.

## Archivos

- modificar android/app/src/main/kotlin/com/frecu/frecu/VoiceEq.kt — `Biquad` con estantes, `tune` y fábrica por tipo; `SoftLimiter` compartido.
- crear android/app/src/main/kotlin/com/frecu/frecu/ShareAudioEq.kt — curvas del canal y ecualizador estéreo con transición y limitador enlazado.
- crear android/app/src/main/kotlin/com/frecu/frecu/ShareAudioPlayer.kt — `AudioTrackSink` con el `AudioTrack` propio y la salida real.
- modificar android/app/src/main/kotlin/com/frecu/frecu/ShareAudioReceiver.kt — fábrica silenciada, reproductores por enlace, volumen y curva.
- modificar android/app/src/main/kotlin/com/frecu/frecu/FrecuShareAudio.kt — método `setTone` del canal.
- modificar docs/audio.md — cadena del audio compartido en quien oye en Android.
- modificar docs/plataforma.md — recepción en estéreo con el `AudioTrack` propio y `setTone` en el contrato.

## Tareas

- [x] T1: Biquads con estantes, `SoftLimiter` y ecualizador estéreo
  - files: android/app/src/main/kotlin/com/frecu/frecu/VoiceEq.kt, android/app/src/main/kotlin/com/frecu/frecu/ShareAudioEq.kt
  - ac: AC5, AC6
  - verify: flutter build apk --debug
- [x] T2: `AudioTrack` propio con el sumidero, fábrica silenciada y `setTone` en el canal
  - files: android/app/src/main/kotlin/com/frecu/frecu/ShareAudioPlayer.kt, android/app/src/main/kotlin/com/frecu/frecu/ShareAudioReceiver.kt, android/app/src/main/kotlin/com/frecu/frecu/FrecuShareAudio.kt
  - ac: AC5, AC6
  - verify: flutter build apk --debug
- [x] T3: Documentar la cadena de Android y `setTone`
  - files: docs/audio.md, docs/plataforma.md
  - ac: AC5, AC6
  - verify: flutter analyze

## Riesgos

- R1: Si el sumidero dejara de recibir tramos con la fábrica silenciada, no sonaría nada (A1) — se nota de inmediato en el Samsung; la alternativa es `DynamicsProcessing` sobre la sesión de la fábrica.
- R2: Dos `AudioTrack` de música abiertos (el de la fábrica, en silencio, y el propio): con relojes o rutas distintos, el propio podría vaciarse o llenarse y dar cortes — 40 ms antes de empezar, búfer de 4 veces el mínimo y descarte si se llena.
- R3: Crear el `AudioTrack` propio en el hilo de WebRTC (primer tramo o cambio de frecuencia) tarda unos milisegundos una sola vez; la fábrica está en silencio, así que no se oye.
- R4: La latencia sube un poco (búfer del propio sobre el de la fábrica); en música no importa y la voz no pasa por aquí.

## Cierre

### Resumen

En Android, quien oye el audio compartido ya no lo oye por la fábrica de recepción (silenciada con `setSpeakerMute(true)`), sino por un `AudioTrack` propio de música en coma flotante estéreo alimentado por un `AudioTrackSink` en cada pista recibida (`ShareAudioPlayer.kt`). Cada tramo pasa por `ShareAudioEq.kt`: pre-ganancia, los filtros de la curva de `setTone` según la salida real (`routedDevice`) y el limitador suave estéreo enlazado (−3 / −1 dBFS). `setVolume` se aplica en el `AudioTrack` propio y `setTone` llega por el canal. `VoiceEq.kt` comparte ahora `Biquad` (con estantes y `tune`) y `SoftLimiter`, con la misma curva y valores de la voz. Verificado compilando (`flutter build apk --debug`) y con `flutter analyze`; AC5 y AC6 quedan para el Samsung.

### Desviaciones

- `follow` de `ShareAudioEq` se partió en `sameShape` y `step` por la regla de complejidad.
- La curva guardada en `ShareAudioReceiver` se olvida al soltar la fábrica, igual que Dart la olvida al cerrar el enlace.

### Decisiones

- El tramo se procesa en el mismo hilo del sumidero y se escribe con `WRITE_NON_BLOCKING`: el búfer del `AudioTrack` propio (4 veces el mínimo) hace de cola corta y, si se llena, se descarta el resto del tramo; no hay hilo ni cola aparte.
- Un reproductor por enlace (con su ecualizador), como las pistas; el `setTone` y el `setVolume` van a todos.
- `Biquad.tune` recalcula los coeficientes en su sitio (sin crear objetos en el hilo de audio) y la transición converge cuando la diferencia baja de 1e-4.
- Un cambio de filtros o de frecuencia de muestreo se aplica de golpe (como la primera curva).

### Pendientes

- P269: probar AC5 y AC6 en el Samsung (suena una sola vez, en estéreo, sin cortes ni eco; la curva se oye; volumen y bajada al 25 %; sin clics al cambiar de salida o de volumen).
