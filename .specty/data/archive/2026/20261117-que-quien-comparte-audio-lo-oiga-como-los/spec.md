---
kind: standard
---

# Que quien comparte audio lo oiga como los receptores y con atenuación

## Objetivo

Hoy, quien comparte audio desde Android oye la música directamente de la app de origen, con el volumen multimedia, y las voces por el volumen de llamada: los dos niveles no cuadran y la música no baja cuando alguien habla. Con este cambio, mientras comparte y alguien lo escucha, Frecu silencia el multimedia del teléfono y reproduce la captura por el flujo de llamada con la misma cadena que los receptores: curva tipo Bose, limitador, entrada suave y bajada al 25 % cuando alguien habla. La música suena al 100 % del audio compartido, se ajusta con los botones de llamada junto con las voces y, al dejar de compartir, el multimedia vuelve como estaba.

## Fuera de alcance

- UI nueva: ni deslizador ni silencio propio para quien comparte (decisión del usuario: 100 % del audio compartido, ajustable con los botones de llamada).
- iOS: no comparte, solo recibe.
- Cambiar lo que se capta, lo que se envía o lo que oyen los receptores.
- Vigilar si la persona vuelve a subir el multimedia a mano mientras comparte: oiría la app de origen y la copia de Frecu.
- Oír el audio propio por Frecu cuando nadie lo escucha: entonces suena directo de la app de origen, como hoy.

## Supuestos

- A1: La captura de reproducción (`AudioPlaybackCaptureConfiguration`) no depende del volumen multimedia: silenciarlo no cambia lo que llega a los receptores. Falta confirmarlo en el Samsung y el Xiaomi.
  - impacto: alto
- A2: `AudioManager.adjustStreamVolume(STREAM_MUSIC, ADJUST_MUTE, 0)` silencia el multimedia al instante, sin permisos ni panel de volumen, y `ADJUST_UNMUTE` lo devuelve con el nivel que tenía. Si después de pedirlo no queda silenciado (volumen fijo, No molestar), no hay monitor y suena como hoy.
  - impacto: alto
- A3: Un `AudioTrack` con `USAGE_VOICE_COMMUNICATION` sigue el volumen de llamada y la salida de la voz (altavoz, auricular, cable o Bluetooth), así que los botones mueven voces y música juntas. Donde la ruta de voz es mono, la música propia suena en mono.
  - impacto: alto
- A4: WebRTC solo lee la captura (`onCaptureBuffer`) mientras hay al menos un enlace de envío conectado. Por eso el monitor se enciende con la primera respuesta y se apaga en cuanto no queda nadie que haya respondido; entre la respuesta y la conexión hay ~1 s de silencio, que la entrada suave disimula.
  - impacto: alto
- A5: Quien comparte oye la música unos 0,1 s después que el video de la app de origen (búfer de la captura más el del `AudioTrack` propio).
- A6: La voz propia también baja la música propia (PTT transmitiendo o voz detectada en Abierto), igual que en los receptores; además entra menos música a su micrófono.
- A7: Si Frecu muere mientras comparte, el multimedia queda silenciado hasta que Frecu vuelve a abrirse (una marca en `SharedPreferences` lo devuelve en `install`) o hasta que la persona lo sube.

## Criterios de aceptación

- AC1: CUANDO comparto y nadie ha respondido mi oferta ENTONCES no se enciende el monitor; CUANDO responde la primera persona ENTONCES se pide `setMonitor {enabled: true}`, el volumen del monitor (`setMonitorVolume`) sube con la entrada suave de 0 a 1 y se envían una vez las curvas del 100 % (`setMonitorTone`); CUANDO responde otra persona ENTONCES no se repite.
- AC2: CUANDO el monitor suena y alguien habla (otra persona, mi PTT transmitiendo o mi voz detectada) ENTONCES su volumen baja a 0,25 y vuelve a 1 al callar, sin reenviar curvas.
- AC3: CUANDO comparto y cambio el volumen o el silencio elegidos para el audio ajeno ENTONCES el monitor sigue al 100 %, no se reenvían curvas y el receptor no recibe nada.
- AC4: CUANDO ya no queda nadie que haya respondido (se fueron o se rehacen sus enlaces) ENTONCES se pide `setMonitor {enabled: false}`, y si luego responde alguien se enciende de nuevo con la entrada suave y las curvas; CUANDO dejo de compartir (`stop`, «Detener», otra persona comparte o se cierra la frecu) ENTONCES se pide `setMonitor {enabled: false}` una sola vez y antes de `stop`.
- AC5: CUANDO la fuente de captura llama a `setMonitor`, `setMonitorVolume` o `setMonitorTone` ENTONCES el canal `frecu/share_audio` recibe `{enabled}`, `{volume}` recortado a 0..1 y `{builtIn, headphones}` con el mismo contrato de `setTone`.
- AC6: CUANDO oigo a otra persona ENTONCES todo sigue como antes (volumen elegido, silencio, bajada, entrada suave y curvas al receptor), con las pruebas de quien escucha pasando sin cambios.
- AC7: En Android, CUANDO llega `setMonitor` encendido mientras se capta ENTONCES el multimedia queda silenciado (si no lo estaba) y la captura suena por un `AudioTrack` de voz, con la curva y el limitador de los receptores; CUANDO se apaga, se detiene la captura o Frecu arranca tras morir compartiendo ENTONCES el multimedia vuelve si Frecu lo silenció; CUANDO Android no deja silenciarlo ENTONCES no hay monitor.
  - test: manual

## Diseño

- **Salida del audio compartido en Dart (`data/repositories/shared_audio_playback.dart`).** `SharedAudioPlayback` saca del repositorio el volumen y la curva (resuelve P263: el repositorio estaba en 499 líneas de código de 500). Suena en una sola salida a la vez, `PlaybackTarget.receiver` (el enlace de recepción) o `PlaybackTarget.monitor` (la escucha propia). Se suscribe a la voz (quién habla, PTT, modo, voz detectada) y guarda el volumen y el silencio elegidos. `play(target)` arranca la entrada suave y envía la curva; `release(target)` la olvida si es la actual. El receptor usa el volumen y el silencio elegidos (`setVolume`/`setTone` del receptor); el monitor usa `sharedAudioMonitorVolume` (1, nuevo en `domain/usecases/shared_audio_volume.dart`), sin silencio, por `setMonitorVolume`/`setMonitorTone` de la captura. La bajada al 25 %, la entrada suave y la curva se calculan igual que hoy. `sharedAudioFadeStep` y `quietly` (llamar a lo nativo sin cortar el flujo) se mudan ahí.
- **Repositorio (`ShareAudioRepositoryImpl`).** Mismo constructor. Cuando cambia la lista de quienes respondieron (`_listenersChanged`, antes `_emitListeners`) o se deja de captar, `_syncMonitor` decide: con captura y alguien que respondió, `setMonitor(enabled: true)` y `play(monitor)`; si no, `release(monitor)` y `setMonitor(enabled: false)`. `_releaseCapture` pone `_capturing = false` antes, así el apagado sale antes de `stop`. La recepción usa `play(receiver)` al poner la respuesta y `release(receiver)` al cerrar el enlace.
- **Canal (Dart).** `ShareAudioCaptureDataSource` gana `setMonitor({required bool enabled})`, `setMonitorVolume(double)` (recortado a 0..1) y `setMonitorTone({builtIn, headphones})`. El mapa de las curvas sale a `toneArguments` en `share_audio_channel.dart`, que usan `setTone` y `setMonitorTone`.
- **Android (`ShareAudioMonitor.kt`, nuevo).** En el hilo principal: `setEnabled(true)` silencia el multimedia con `ADJUST_MUTE` si no lo estaba (y guarda la marca `media_muted` en `SharedPreferences` `frecu_share_audio`), comprueba `isStreamMute` y, si quedó silenciado, crea un `ShareAudioPlayer` con `USAGE_VOICE_COMMUNICATION` y le aplica el volumen (0 hasta que llegue uno) y la curva guardados. `setEnabled(false)` suelta el reproductor y, si Frecu lo silenció, `ADJUST_UNMUTE` y borra la marca. `feed(buffer, bytes, timestamp)`, en el hilo de captura, pasa el tramo leído al reproductor (`onData`, PCM 16 bits estéreo a 48 kHz). `restoreMedia(context)` devuelve el multimedia si quedó la marca.
- **Android (`FrecuShareAudio.kt`, puntual).** Métodos `setMonitor`, `setMonitorVolume`, `setMonitorTone` (con `ShareTone.parse`); `onCaptureBuffer` alimenta el monitor después de medir el nivel; `releaseCapture` apaga el monitor antes de soltar la captura; `install` llama a `ShareAudioMonitor.restoreMedia`. `ShareAudioPlayer` recibe el `usage` de su `AudioTrack` (por defecto `USAGE_MEDIA`, como hoy en los receptores).
- **Docs.** `docs/audio.md` describe la escucha propia, el contrato de los tres métodos y los límites (latencia, mono en la ruta de voz, multimedia silenciado).

## Archivos

- crear lib/features/share_audio/data/repositories/shared_audio_playback.dart — `SharedAudioPlayback`, `PlaybackTarget`, `sharedAudioFadeStep` y `quietly`, sacados del repositorio y con el monitor.
- modificar lib/features/share_audio/data/repositories/share_audio_repository_impl.dart — usar `SharedAudioPlayback` y encender o apagar el monitor según quienes respondieron.
- modificar lib/features/share_audio/domain/usecases/shared_audio_volume.dart — `sharedAudioMonitorVolume`.
- modificar lib/features/share_audio/data/datasources/share_audio_channel.dart — `toneArguments`, el mapa común de las curvas.
- modificar lib/features/share_audio/data/datasources/shared_audio_receiver_datasource.dart — `setTone` con `toneArguments`.
- modificar lib/features/share_audio/data/datasources/share_audio_capture_datasource.dart — `setMonitor`, `setMonitorVolume` y `setMonitorTone`.
- crear test/features/share_audio/data/share_audio_monitor_channel_test.dart — contrato de los tres métodos en el canal (AC5).
- crear test/features/share_audio/data/share_audio_monitor_test.dart — cuándo el repositorio enciende, baja y apaga el monitor (AC1–AC4).
- crear android/app/src/main/kotlin/com/frecu/frecu/ShareAudioMonitor.kt — escucha propia: silenciar y devolver el multimedia, reproductor de voz, volumen y curva.
- modificar android/app/src/main/kotlin/com/frecu/frecu/FrecuShareAudio.kt — métodos del monitor, alimentarlo con la captura, apagarlo al soltarla y devolver el multimedia al instalar.
- modificar android/app/src/main/kotlin/com/frecu/frecu/ShareAudioPlayer.kt — `usage` de su `AudioTrack` configurable.
- modificar docs/audio.md — escucha propia de quien comparte.

## Tareas

- [x] T1: Sacar el volumen y la curva del repositorio a `SharedAudioPlayback`, sin cambiar el comportamiento
  - files: lib/features/share_audio/data/repositories/shared_audio_playback.dart, lib/features/share_audio/data/repositories/share_audio_repository_impl.dart
  - ac: AC6
  - verify: flutter test test/features/share_audio
- [x] T2: Métodos del monitor en el canal (`setMonitor`, `setMonitorVolume`, `setMonitorTone`) y `toneArguments` común
  - files: lib/features/share_audio/data/datasources/share_audio_channel.dart, lib/features/share_audio/data/datasources/shared_audio_receiver_datasource.dart, lib/features/share_audio/data/datasources/share_audio_capture_datasource.dart, test/features/share_audio/data/share_audio_monitor_channel_test.dart
  - ac: AC5
  - verify: flutter test test/features/share_audio/data
- [x] T3: El repositorio enciende, baja y apaga el monitor
  - files: lib/features/share_audio/domain/usecases/shared_audio_volume.dart, lib/features/share_audio/data/repositories/shared_audio_playback.dart, lib/features/share_audio/data/repositories/share_audio_repository_impl.dart, test/features/share_audio/data/share_audio_monitor_test.dart
  - ac: AC1, AC2, AC3, AC4, AC6
  - verify: flutter test test/features/share_audio
- [x] T4: Monitor en Android y docs
  - files: android/app/src/main/kotlin/com/frecu/frecu/ShareAudioMonitor.kt, android/app/src/main/kotlin/com/frecu/frecu/FrecuShareAudio.kt, android/app/src/main/kotlin/com/frecu/frecu/ShareAudioPlayer.kt, docs/audio.md
  - ac: AC7
  - verify: flutter build apk --debug

## Riesgos

- R1: Si A1 falla en algún teléfono (la captura baja con el multimedia), los receptores oirían silencio. Mitigación: probarlo en el Samsung y el Xiaomi antes de publicar; si falla, apagar el monitor es quitar la llamada a `setMonitor` en el repositorio.
- R2: Si algún teléfono no crea el `AudioTrack` de voz en coma flotante estéreo, quien comparte oiría silencio con el multimedia apagado. Mitigación: queda en el registro (`Could not create the shared audio output`) y se anota para probarlo en teléfonos.
- R3: `FrecuShareAudio.kt` y `ShareAudioPlayer.kt` también pueden tocarse en el cambio del micrófono con auriculares. Mitigación: cambios puntuales y la lógica nueva en un archivo aparte.

## Cierre

### Resumen

Quien comparte audio desde Android ahora lo oye como los receptores. Con la primera respuesta a su oferta, el repositorio pide `setMonitor`. `ShareAudioMonitor.kt` silencia el multimedia (si no lo estaba) y reproduce la captura por un `ShareAudioPlayer` de voz, con la curva tipo Bose y el limitador. Dart lleva la entrada suave, la bajada al 25 % cuando alguien habla y las curvas del 100 % con `SharedAudioPlayback`, que también sacó el volumen y la curva del repositorio (P263). Al irse el último oyente, al detener o al reabrir Frecu tras morir compartiendo, el multimedia vuelve.

### Desviaciones

- `FrecuShareAudio.handle` pasaba de 50 líneas: los tres métodos del monitor van en `handleMonitor`, y `setTone` y `setMonitorTone` comparten la lectura de las curvas (`setTone(call, result) { … }`).
- `docs/dominio.md` gana el término «Escucha propia».

### Decisiones

- El monitor se enciende y se apaga según quienes respondieron (`_listenersChanged` → `_syncMonitor`), sin espera: si se rehacen todos los enlaces, la app de origen suena directo hasta la nueva respuesta.
- La escucha propia no usa el volumen ni el silencio elegidos para el audio ajeno (`sharedAudioMonitorVolume` = 1), como pidió el usuario.
- Antes de que Dart fije el volumen, el reproductor del monitor nace en 0, para no sonar fuerte antes de la entrada suave.
- Si Android no deja silenciar el multimedia (`isStreamMute` sigue falso), no hay monitor: mejor la app de origen sola que oír las dos.

### Pendientes

- P341: confirmar en el Samsung y el Xiaomi que la captura no depende del volumen multimedia (A1).
- P342: probar en teléfonos la escucha propia (AC7): latencia ~0,1 s, nivel con los botones de llamada, bajada al 25 %, salidas y mono, y que el multimedia vuelva.
- `share_audio_repository_impl.dart` (429 líneas de código) y `FrecuShareAudio.kt` (479) siguen sobre el aviso de 300 líneas; quedan por debajo del máximo.
