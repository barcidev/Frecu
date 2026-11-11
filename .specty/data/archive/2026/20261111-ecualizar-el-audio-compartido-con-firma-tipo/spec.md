---
kind: epic
---

# Ecualizar el audio compartido con firma tipo Bose

## Objetivo

Quien escucha el audio que comparte otra persona lo oye siempre ecualizado al reproducirlo, en Android y en iPhone, con un carácter «tipo Bose»: graves llenos y controlados, medios limpios, agudos suaves, más graves a volumen bajo (loudness) y un limitador para que no distorsione. La curva se adapta al volumen propio del audio compartido y a la salida real (altavoz del teléfono o audífonos), sin interruptor ni pantalla nueva.

## Fuera de alcance

- Interruptor, ajustes o UI para la ecualización; elegir otras curvas o presets.
- Ecualizar en quien comparte o lo que se envía (Opus, SDP y captura no cambian).
- Cambiar la ecualización de la voz (`VoiceEq`): solo se reorganiza su código para compartir el limitador y los biquads, con la misma curva y los mismos valores.
- Cambiar el volumen, la bajada al 25 % al hablar o la entrada suave de 1 s (reglas de `sharedAudioVolume` y `fadeIn`).
- Copiar el DSP de Bose (es propio): solo se busca un carácter parecido con filtros RBJ.
- Medir la curva en teléfonos reales (queda como prueba manual de AC5 y AC6).

## Supuestos

- A1: En Android ningún gancho de la fábrica de recepción modifica lo que suena en estéreo: `PlaybackSamplesReadyCallback` recibe una copia después de `AudioTrack.write` (visto con `javap` en `WebRtcAudioTrack$AudioTrackThread.run` de libwebrtc 150.7871.04), y el procesado de render de `ExternalAudioProcessingFactory` (`setRenderPreProcessing`) pasa por la APM, que procesa el render en mono y su `process(numBands, numFrames, buffer)` no tiene canales. Por eso se usa un `AudioTrack` propio: un `AudioTrackSink` en la pista recibida (`org.webrtc.AudioTrack.addSink`) recibe los tramos decodificados (PCM 16 bits intercalado) antes de la ganancia de salida, la fábrica deja de sonar con `JavaAudioDeviceModule.setSpeakerMute(true)` (sigue pidiendo los tramos, así que el sumidero sigue recibiéndolos al ritmo de su reproducción) y el audio ecualizado sale por un `android.media.AudioTrack` estéreo en coma flotante con los mismos atributos de música (`USAGE_MEDIA`, `CONTENT_TYPE_MUSIC`). Verificar en el Samsung que suena una sola vez, en estéreo, sin cortes ni eco, y que la curva se oye (AC5).
  - impacto: alto
- A2: La salida real se lee en lo nativo, no en Dart: en Android la `routedDevice` del `AudioTrack` propio (con `addOnRoutingChangedListener`), porque la música (`USAGE_MEDIA`) no siempre sigue la ruta de la voz que elige audioswitch con `MODE_IN_COMMUNICATION`; en iOS `AVAudioSession.currentRoute` (la misma ruta de la sesión de la voz), al empezar y con cada `routeChangeNotification`. Es «del teléfono» si sale por el altavoz o el auricular integrados (`TYPE_BUILTIN_SPEAKER`, `TYPE_BUILTIN_SPEAKER_SAFE`, `TYPE_BUILTIN_EARPIECE`; `.builtInSpeaker`, `.builtInReceiver`) o si aún no se conoce; con cualquier otra (cable, USB, Bluetooth) son «audífonos». Por eso Dart calcula y envía las dos curvas y lo nativo usa la de su salida, y cambiarla es inmediato y sin ida y vuelta.
  - impacto: alto
- A3: Curva propuesta, ajustable tras oírla: pre-ganancia −6 dB; estante bajo +5 dB a 90 Hz (Q 0,7); campana −2 dB a 300 Hz (Q 1); campana −1,5 dB a 2,5 kHz (Q 1,4); estante alto +2 dB a 10 kHz (Q 0,7). En el altavoz del teléfono, paso alto a 120 Hz (Q 0,707) y el estante bajo a 180 Hz con +3 dB. Con audífonos se añade un paso alto subsónico a 20 Hz (Q 0,707), inaudible, para que las dos curvas tengan los mismos cinco filtros en el mismo orden (así se interpolan filtro a filtro) y el realce de graves no gaste margen en infrasonidos.
  - impacto: alto
- A4: Loudness: el estante bajo suma +4 dB con el volumen elegido del audio compartido en 30 % o menos y baja lineal hasta 0 dB en 100 %, igual con altavoz y con audífonos. Cuenta el volumen elegido en este teléfono, no el aplicado: la bajada al 25 % mientras alguien habla, la entrada suave y el silencio no cambian la curva.
- A5: El limitador es el de la voz, enlazado en estéreo (una sola envolvente con el pico de los dos canales y la misma ganancia en ambos): ataque 1 ms, liberación 80 ms, umbral −3 dBFS y techo −1 dBFS, doblando con `tanh` lo que pase el umbral, sin recorte duro. El volumen va después del limitador (`AudioTrack.setVolume` en Android, que el sistema aplica con rampa; el `volume` del nodo en iOS), así que el limitador trabaja igual a cualquier volumen.
- A6: Sin clics al cambiar de volumen o de salida: lo nativo acerca cada parámetro (dB y Q en lineal, frecuencias en escala logarítmica, pre-ganancia) a su objetivo una vez por tramo con una constante de tiempo de 50 ms, y solo entonces recalcula los coeficientes RBJ, conservando el estado de cada filtro. La primera curva que llega se aplica sin transición. Antes de recibir una curva el audio pasa sin ecualizar (solo con el limitador).
- A7: Ambas plataformas trabajan a 48 kHz (la fábrica de recepción y el nodo de iOS); los coeficientes se calculan en lo nativo con la frecuencia real del tramo, así que Dart solo envía parámetros (filtro, Hz, Q, dB), no coeficientes.

## Criterios de aceptación

- AC1: CUANDO se calcula la curva con audífonos y el volumen al 100 % ENTONCES es pre-ganancia −6 dB, paso alto a 20 Hz, estante bajo +5 dB a 90 Hz (Q 0,7), campana −2 dB a 300 Hz (Q 1), campana −1,5 dB a 2,5 kHz (Q 1,4) y estante alto +2 dB a 10 kHz (Q 0,7), en ese orden; CUANDO es con el altavoz del teléfono ENTONCES el paso alto está a 120 Hz y el estante bajo a 180 Hz con +3 dB, y lo demás igual.
- AC2: CUANDO el volumen elegido es 30 % o menos ENTONCES el estante bajo suma +4 dB; CUANDO está entre 30 % y 100 % ENTONCES suma lo proporcional (p. ej. +2 dB al 65 %); CUANDO es 100 % ENTONCES no suma nada; el volumen fuera de 0..1 se recorta.
- AC3: CUANDO quien escucha empieza a oír el audio compartido ENTONCES se envía al canal `setTone` con las curvas del altavoz y de audífonos para su volumen elegido; CUANDO cambia el volumen elegido ENTONCES se reenvían; CUANDO alguien habla, se silencia o entra la entrada suave ENTONCES no se reenvían (solo cambia `setVolume`).
- AC4: CUANDO la fuente de recepción envía `setTone` ENTONCES el canal recibe `{builtIn: {preGainDb, bands}, headphones: {preGainDb, bands}}` con cada filtro como `{filter, hz, q, db}` (`filter` en `highPass`, `lowShelf`, `peaking`, `highShelf`).
- AC5: CUANDO se oye el audio compartido en Android ENTONCES suena una sola vez, en estéreo, por el `AudioTrack` propio con la curva de su salida real y el limitador, y el volumen propio sigue funcionando (incluida la bajada al 25 %).
  - test: manual
- AC6: CUANDO se oye en un iPhone ENTONCES el render de `ShareAudioReceiver.swift` aplica la curva de la salida real y el limitador antes del nodo; CUANDO se cambia de altavoz a audífonos (o al revés) o se mueve el volumen ENTONCES la curva cambia sin clics, en Android y en iPhone.
  - test: manual

## Diseño

- **Dart puro (`domain`).** `entities/shared_audio_tone.dart`: `enum ToneFilter { highPass, lowShelf, peaking, highShelf }`, `enum SharedAudioOutput { builtIn, headphones }` y, con Freezed, `ToneBand {filter, hz, q, db}` y `SharedAudioTone {preGainDb, bands}`. `usecases/shared_audio_tone.dart`: `sharedAudioLoudnessDb(volume)` (4 dB en ≤ 0,3, lineal a 0 en 1) y `sharedAudioTone(volume, output:)` con los cinco filtros de AC1 y el loudness sumado al estante bajo. Constantes con nombre para cada valor.
- **Canal.** `SharedAudioReceiverDataSource.setTone({builtIn, headphones})` → `setTone {builtIn: {preGainDb, bands: [{filter, hz, q, db}]}, headphones: …}`. La conversión a mapa vive en el datasource.
- **Repositorio.** `ShareAudioRepositoryImpl` guarda el volumen elegido con el que envió la última curva; `_applyTone()` la envía (con `_quietly`) al empezar a oír (junto a `_startFade`) y cuando `setVolume` cambia el volumen elegido, solo si hay recepción. Al cerrar la recepción se olvida, para reenviarla con el próximo enlace. `setMuted`, quién habla y la entrada suave no la tocan. El contrato `ShareAudioRepository` no cambia.
- **Biquads y limitador compartidos.** En `VoiceEq.kt` y en `AppDelegate.swift`, `Biquad` gana `lowShelf` y `highShelf` (recetario RBJ con Q), una fábrica por tipo de filtro y `retune(…)`, que copia los coeficientes de otro biquad conservando el estado. El limitador de `VoiceEq` pasa a `SoftLimiter(sampleRate, fullScale, thresholdDb, ceilingDb)` con `gain(level)` (envolvente de pico) y `fold(sample)` (`tanh` hacia el techo); `VoiceEq` lo usa con sus mismos valores (−3 / −0,3 dBFS a escala ±32768). En Swift, `Biquad` y `SoftLimiter` dejan de ser `fileprivate` para usarlos desde `ShareAudioReceiver.swift`.
- **Ecualizador estéreo (igual en Kotlin y Swift).** `ShareAudioEq`: recibe las dos curvas (`setTone`) y procesa tramos estéreo en coma flotante (±1) con la salida actual: pre-ganancia → cinco biquads por canal → `SoftLimiter` enlazado (−3 / −1 dBFS). Una vez por tramo acerca los parámetros al objetivo (A6) y, si cambiaron, re-sintoniza los biquads. Las curvas se guardan con un lock; el hilo de audio las lee al empezar cada tramo.
- **Android.** `ShareAudioPlayer.kt` (`AudioTrackSink`): convierte cada tramo a coma flotante estéreo (un tramo mono se duplica), lo pasa por `ShareAudioEq` y lo escribe sin bloquear en un `android.media.AudioTrack` propio (`ENCODING_PCM_FLOAT`, estéreo, frecuencia del tramo, atributos de música, búfer de 4 veces el mínimo); empieza a sonar con 40 ms escritos y se recrea si cambia la frecuencia. Lee la salida con `routedDevice` y `addOnRoutingChangedListener`. `ShareAudioReceiver.kt` crea un reproductor con la fábrica, la silencia con `setSpeakerMute(true)`, engancha el sumidero en `onTrack` (y lo quita al cerrar), pasa `setVolume` al `AudioTrack` propio y `setTone` al ecualizador, y lo libera con la fábrica. `FrecuShareAudio.kt` añade `setTone` al canal.
- **iOS.** `StereoPlayoutDevice` tiene un `ShareAudioEq` y lee la salida de `AVAudioSession.currentRoute` al inicializar y con `routeChangeNotification`; `PlayoutRenderer.render` lo aplica a `left`/`right` después de convertir de Int16 y antes de devolver el tramo al `AVAudioSourceNode`. `setTone` del canal llega a `device.setTone`. El `volume` del nodo sigue igual.
- **Docs.** `docs/audio.md` describe la cadena del audio compartido en quien escucha, el `AudioTrack` propio de Android y `setTone`.

## Cortes

- C1: Curva tipo Bose en Dart puro y envío por el canal (`SharedAudioTone` en `lib/features/share_audio/domain/`, cálculo de las curvas del altavoz y de audífonos según el volumen elegido, `setTone` en `shared_audio_receiver_datasource.dart` y su envío desde `share_audio_repository_impl.dart`, pruebas `shared_audio_tone_test.dart` y `shared_audio_tone_channel_test.dart`, y el contrato `setTone` en `docs/audio.md`)
  - ac: AC1, AC2, AC3, AC4
- C2: Ecualizador y `AudioTrack` propio en Android (`ShareAudioEq.kt` con los biquads de `VoiceEq.kt`, `ShareAudioPlayer.kt` con `AudioTrackSink` y la fábrica silenciada, `ShareAudioReceiver.kt`, `FrecuShareAudio.kt`, y su parte de `docs/audio.md`)
  - ac: AC5, AC6
  - depends: C1
- C3: Ecualizador en el render de iOS (`ShareAudioReceiver.swift` aplica la curva de la salida real y el limitador antes del nodo, con los biquads de `AppDelegate.swift`, y su parte de `docs/audio.md`)
  - ac: AC6
  - depends: C1

## Riesgos

- R1: Si el sumidero llegara después de la ganancia de salida o dejara de recibir tramos con la fábrica silenciada, en Android no sonaría o sonaría sin volumen (A1) — se nota de inmediato al probar; la pista recibida queda con volumen 1 y el volumen se aplica en el `AudioTrack` propio. Si no funciona, la alternativa es `DynamicsProcessing` sobre la sesión de audio de la fábrica.
- R2: Dos `AudioTrack` de música abiertos (el de la fábrica, en silencio, y el propio): si el sistema los rutea distinto o el del propio se vacía, puede haber cortes — búfer de 4 veces el mínimo, 40 ms antes de empezar y escritura sin bloqueo (si se llena, se descarta el resto del tramo).
- R3: La pre-ganancia de −6 dB hace que el audio compartido suene algo más bajo que antes a igual volumen — se compensa subiendo el volumen propio; se ajusta tras oírlo (A3).
- R4: En Android los tests no ejercitan lo nativo; las pruebas de `share_audio_listener_test.dart` usan un receptor falso sin `setTone`, cuya llamada falla dentro de `_quietly` y solo deja un aviso en el registro, sin cambiar lo que comprueban.

## Cierre

### Resumen

El audio compartido se ecualiza siempre en el teléfono de quien escucha, con una firma tipo Bose: pre-ganancia −6 dB, paso alto, estante bajo de graves llenos, campanas que limpian 300 Hz y suavizan 2,5 kHz, estante alto de aire y un limitador estéreo enlazado (−3/−1 dBFS). Dart calcula en puro las curvas del altavoz del teléfono y de audífonos según el volumen elegido, con loudness de hasta +4 dB en los graves a volumen bajo, y las envía por `setTone` (C1). Android deja en silencio la fábrica de recepción y reproduce los tramos de un `AudioTrackSink` por un `AudioTrack` propio de música en estéreo, con la curva de su `routedDevice` (C2). iOS la aplica en el render de `StereoPlayoutDevice`, con la curva de la ruta de `AVAudioSession` (C3). Los cambios de curva no hacen clics. `Biquad` y `SoftLimiter` quedan compartidos con la ecualización de la voz, que no cambia. Con todo develop incorporado pasan `flutter analyze`, las 1415 pruebas y `flutter build apk --debug`.

### Desviaciones

- Empezó como cambio estándar; `propose` lo rechazó por tamaño (3 módulos) y pasó a épica de 3 cortes.
- Con audífonos se suma un paso alto subsónico a 20 Hz, para que las dos curvas tengan los mismos filtros y se interpolen sin clics.
- El auricular del teléfono usa la curva del altavoz (`builtIn`), por ser un parlante pequeño sin graves profundos.
- C1: Freezed con `makeCollectionsUnmodifiable: false`, como `RoomSuccession`, para que compile.

### Decisiones

- El usuario eligió ecualizar en quien escucha, siempre activa y con firma tipo Bose (no se copia su DSP, que es propio).
- En Android ningún gancho de la fábrica de libwebrtc 150 cambia lo que suena (comprobado con `javap`), por eso el `AudioTrack` propio.
- La salida real la detecta lo nativo; Dart envía las dos curvas y no toca `VoiceRepository`.

### Pendientes

- Oírlo en teléfonos reales: en el Samsung, que suene una sola vez, en estéreo, sin cortes ni clics, con volumen y bajada al 25 % (P269); en un iPhone, la curva por altavoz y audífonos (P266).
- Archivos largos: `share_audio_repository_impl.dart` en 499 líneas (P263), `FrecuShareAudio.kt`, `AppDelegate.swift` y `ShareAudioReceiver.swift` pasan de 300 (P265).
