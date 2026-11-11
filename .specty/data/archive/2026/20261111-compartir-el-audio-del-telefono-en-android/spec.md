---
kind: epic
---

# Compartir el audio del teléfono en Android

## Objetivo

Una persona con Android 10 o más comparte con su frecu lo que suena en su teléfono (el navegador, un video, un juego), con calidad de música y en una pista aparte de la voz. Las demás personas lo oyen en Android y en iPhone, por debajo de las voces. La opción va en la cabecera de la frecu. Para que el nombre de la frecu se lea completo, se quita de la cabecera la tarjeta de la nota y sus Hz, en todos los teléfonos. Mientras hay audio compartido, el botón de hablar se compacta para que todo quepa en la pantalla. Lo pidió el usuario («quiero una pista aparte porque quiero full calidad de audio») y aprobó el prototipo `docs/diseno/prototipo/compartir-audio.html`.

## Fuera de alcance

- Compartir desde iPhone o desde Android 9 o anterior: el sistema no deja captar el audio de otras apps. Ahí el botón no aparece, pero se escucha igual.
- Compartir la pantalla o video.
- Captar apps que bloquean la captura (Spotify, Netflix y otras con DRM): llegan en silencio, sin aviso propio.
- Compartir llamadas, notificaciones o las voces de la frecu.
- Bajar el audio en el teléfono de quien comparte mientras alguien habla: allí suena su app original y Frecu no la toca. El audio baja en los teléfonos que lo escuchan.
- Reenviar el audio compartido por el anfitrión en frecus mezcladas (red de Frecu sin internet con invitados por internet): sigue la misma limitación que la voz.
- Grabar el audio compartido o guardarlo.
- Mover la nota y sus Hz a otro lugar de la frecu: se quita de la cabecera y nada más. La hoja de invitar y la pantalla de frecu cerrada siguen mostrando la nota.

## Supuestos

- A1: libwebrtc 150.7871.04, la que trae flutter_webrtc 1.6.3 y que la app ya compila con `compileOnly`, deja crear una segunda `PeerConnectionFactory` en el mismo proceso. Su `JavaAudioDeviceModule` funciona sin `AudioRecord` (`setAudioRecordEnabled(false)`). En ese modo, el hilo de captura llena el búfer con ceros y llama a `AudioBufferCallback.onBuffer`, que puede escribir encima las muestras captadas. Es lo que se ve en el bytecode del AAR. No abre el micrófono.
  - impacto: alto
- A2: Si `onBuffer` se bloquea en la lectura del `AudioRecord` de captura (10 ms por tramo), eso marca el ritmo del hilo de captura. Sin `AudioRecord`, el bucle de WebRTC no espera por su cuenta.
  - impacto: alto
- A3: La salida de audio de flutter_webrtc, en modo voz, es mono en Android (`setUseStereoOutput` solo con `bypassVoiceProcessing`) y en iOS (VPIO). Por eso el audio compartido no se recibe con flutter_webrtc, sino con una segunda `PeerConnectionFactory` nativa de solo recepción y salida estéreo propia: en Android un `JavaAudioDeviceModule` con `setUseStereoOutput(true)` y `AudioAttributes` de música (`USAGE_MEDIA`, `CONTENT_TYPE_MUSIC`), y en iOS un `RTCAudioDevice` propio (WebRTC-SDK 150.7871.04 expone `initWithEncoderFactory:decoderFactory:audioDevice:`) que reproduce en estéreo con `AVAudioEngine`, junto a la sesión `playAndRecord` de la voz.
  - impacto: alto
- A4: El volumen del audio compartido se fija en la salida nativa de su segunda fábrica (la ganancia del `AudioTrack` en Android y del nodo de `AVAudioEngine` en iOS), sin tocar las voces.
- A5: Android 14 o más exige que el servicio en primer plano ya tenga el tipo `mediaProjection` antes de `getMediaProjection`, y pide el permiso en cada sesión. En Android 10 a 13 basta con declarar el tipo en el manifiesto y pasar el servicio a primer plano con él.
  - impacto: alto
- A6: Una pista de 96 kbps por oyente, como mucho 5 oyentes (≈ 480 kbps de subida para quien comparte), cabe en la red local y por internet con TURN.
- A7: La versión del protocolo no cambia (`v=1`): los mensajes nuevos son aditivos y una app anterior los descarta, así que no oye el audio compartido, pero la frecu sigue igual.

## Criterios de aceptación

- AC1: CUANDO se muestra la cabecera de una frecu, en cualquier teléfono y con o sin nota, ENTONCES no aparece la tarjeta de la nota ni sus Hz, y se leen el nombre de la frecu y la línea del anfitrión.
- AC2: CUANDO el teléfono admite compartir audio (Android 10 o más) ENTONCES la cabecera lleva un cuarto botón «Compartir audio» (icono de transmitir) junto a Mensajes, Invitar y Salir. CUANDO no lo admite (iPhone, Android 9 o menos) ENTONCES la cabecera lleva solo los tres de siempre.
- AC3: CUANDO se toca «Compartir audio» y nadie comparte ENTONCES se abre la hoja «Compartir audio». La hoja dice qué se comparte (navegador, videos, juegos y la mayoría de apps) y qué no (apps que lo bloquean, como Spotify o Netflix, llegan en silencio; llamadas, notificaciones y las voces de la frecu no se comparten). Lleva el botón «Compartir audio» y debajo «Android te pedirá permiso cada vez». Ningún texto dice «solo en Android».
- AC4: CUANDO otra persona ya comparte ENTONCES el botón de la cabecera se ve apagado, y la hoja dice «<Nombre> ya está compartiendo audio. Cuando termine podrás compartir el tuyo.» con el botón «Compartir audio» desactivado.
- AC5: CUANDO se toca «Compartir audio» en la hoja ENTONCES Android muestra su diálogo de grabación o transmisión. CUANDO se cancela ENTONCES no se comparte nada y la frecu sigue igual. CUANDO se acepta ENTONCES el servicio de la frecu pasa a primer plano también con el tipo `mediaProjection` y empieza la captura del audio de medios y juegos del teléfono.
  - test: manual
- AC6: CUANDO alguien empieza a compartir ENTONCES envía `share_audio` con `active: true`, y el anfitrión lo reparte a los demás con su id. CUANDO otra persona ya comparte ENTONCES el anfitrión no lo reparte, y le devuelve a quien lo pidió el `share_audio` de quien comparte. Quien lo pidió detiene su captura y ve la hoja ocupada.
- AC7: CUANDO alguien comparte ENTONCES abre hacia cada persona de la frecu un enlace WebRTC aparte del de la voz, con `share_offer`, `share_answer` y `share_ice`. Su oferta y la respuesta llevan en el `a=fmtp` de Opus `stereo=1`, `sprop-stereo=1`, `maxaveragebitrate=96000`, `maxplaybackrate=48000` y `useinbandfec=1`. La voz conserva su enlace, su Opus a 48 kbps y su PTT o micrófono abierto sin cambios. Quien llega mientras se comparte recibe su propia oferta.
- AC8: CUANDO se capta el audio compartido ENTONCES va sin cancelación de eco, sin supresión de ruido, sin control de ganancia, sin ecualización ni limitador, con entrada estéreo a 48 kHz y sin abrir el micrófono por segunda vez. La voz de quien comparte se sigue oyendo igual en los demás teléfonos.
  - test: manual
- AC9: CUANDO alguien comparte ENTONCES su teléfono muestra una franja sobre los controles con su nivel, «Compartes el audio», el tiempo y el número de personas que lo oyen («01:12 · 4 personas») y el botón «Detener»; la isla «Compartes audio · mm:ss», y «Tú · compartes audio» bajo su nombre en la malla.
- AC10: CUANDO alguien empieza a compartir ENTONCES las demás personas, en Android y en iPhone, ven el aviso «<Nombre> empezó a compartir audio», la isla «<Nombre> comparte audio», «Comparte audio» bajo su nombre en la malla y una franja «Audio de <Nombre>» con su firma, un deslizador de volumen y el botón de silenciar; el audio entra en 1 s, desde 0 hasta su volumen.
- AC11: CUANDO quien escucha mueve el volumen o silencia el audio compartido ENTONCES solo cambia ese audio en su teléfono: las voces no cambian, no se envía nada y nadie recibe aviso. Con el audio silenciado, el deslizador marca 0 y el botón dice «Activar».
- AC12: CUANDO alguien habla (PTT o voz detectada en micrófono abierto, propia o de otra persona) mientras se comparte audio ENTONCES ese audio baja al 25 % de su volumen en cada teléfono que lo oye y vuelve al terminar la voz. La franja de quien comparte dice «Baja mientras alguien habla».
- AC13: CUANDO hay una franja de audio compartido (propia o ajena) ENTONCES el botón de hablar se dibuja al 76 % de su tamaño y la pantalla entera cabe sin desbordarse en un teléfono de 360 × 640 dp. CUANDO la franja desaparece ENTONCES vuelve a su tamaño.
- AC14: CUANDO quien comparte toca «Detener», el botón «Detener» de la notificación o el aviso de Android ENTONCES el audio compartido se detiene. También se detiene cuando esa persona sale o cuando se cierra la frecu. Al detenerse se cierran los enlaces del audio compartido, se envía `share_audio` con `active: false`, el servicio deja el tipo `mediaProjection` y las franjas desaparecen en todos los teléfonos. CUANDO quien comparte deja la frecu sin avisar (`peer_left`) ENTONCES los demás quitan su audio compartido igual.
- AC15: CUANDO la frecu de quien comparte se pone a reconectar ENTONCES deja de enviar el audio compartido (pista desactivada). CUANDO vuelve ENTONCES reanuda el envío sin pedir permiso otra vez. Si se le acaba la reconexión, se detiene como en AC14.
- AC16: CUANDO se comparte audio en Android ENTONCES la notificación de la frecu lleva el botón «Detener» (icono de parar) y su subtítulo dice lo mismo que la isla.
- AC18: CUANDO se escucha audio compartido en Android o en iPhone ENTONCES suena en estéreo (los dos canales llegan distintos a la salida), con banda completa y por la misma salida que la frecu (altavoz, auricular o Bluetooth), mientras las voces siguen por su camino de siempre.
  - test: manual
- AC17: CUANDO la app está en inglés ENTONCES los textos de la cabecera, la hoja, las franjas, la isla, el aviso y la malla salen en inglés. Ninguno está escrito directo en un widget.

## Diseño

- **Captura (Android, `FrecuShareAudio.kt`, canal `frecu/share_audio`).**
  - `supported` devuelve `SDK_INT >= 29`.
  - `start(iceServers)` pide el permiso con `MediaProjectionManager.createScreenCaptureIntent` (en Android 14 o más, con `MediaProjectionConfig.createConfigForDefaultDisplay()`). Con el permiso, pasa el servicio a `microphone|mediaProjection` (y `location` si se comparte la ubicación), crea la `MediaProjection` y un `AudioRecord` con `AudioPlaybackCaptureConfiguration` (`USAGE_MEDIA`, `USAGE_GAME`, `USAGE_UNKNOWN`), PCM 16 bits estéreo a 48 kHz.
  - Crea una segunda `PeerConnectionFactory`. Su `JavaAudioDeviceModule` lleva `setUseStereoInput(true)`, `setSampleRate(48000)`, sin AEC ni NS por hardware y un `AudioBufferCallback` que lee del `AudioRecord` de captura. Se llama `setAudioRecordEnabled(false)`. El `AudioSource` lleva `googEchoCancellation`, `googNoiseSuppression`, `googAutoGainControl` y `googHighpassFilter` en `false`, sin `AudioProcessingFactory` propia, así que no pasa por la cadena del viento, la ecualización ni el limitador.
  - `createOffer(peerId)` crea el enlace de solo envío con una pista de esa fuente y devuelve la oferta. Los demás métodos: `setLocal(peerId, sdp)`, `setAnswer(peerId, sdp)`, `addIce(peerId, …)`, `closePeer(peerId)`, `setSending(bool)` (desactiva la pista mientras reconecta) y `stop()`.
  - Eventos: `ice` (peerId y candidato), `level` (nivel de la captura, para la franja) y `stopped` (`MediaProjection.Callback.onStop`: aviso de Android o pantalla bloqueada por el sistema).
  - La segunda fábrica usa el mismo `HotspotNetworkDetector` global, así que también sale por la zona Wi-Fi.
- **Servicio.** `FrecuRoomService` suma `mediaProjection` a sus tipos mientras se comparte (método `setMediaProjection`, como `setLocationActive`). El manifiesto declara `microphone|location|mediaProjection` y `FOREGROUND_SERVICE_MEDIA_PROJECTION`. La notificación tiene la acción nueva `stopShare`.
- **Protocolo (aditivo, `v=1`).**
  - `share_audio`, peer → todos (vía host), con `peerId` y `active`. El anfitrión fuerza el `peerId` y arbitra que comparta una persona a la vez. Guarda quién comparte y no reparte un `active: true` de otra persona: a esa persona le responde con el `share_audio` vigente. Olvida a quien comparte con su `active: false` o su salida.
  - Quien comparte reenvía su `share_audio` cuando entra alguien (`peer_joined`), como `talk_state`.
  - `share_offer`, `share_answer` y `share_ice`, peer → peer (vía host), con la forma de `offer`, `answer` e `ice`. Son tipos nuevos para que una app anterior no los confunda con la voz.
- **SDP.** `tuneOpusMusic(String sdp)` en `opus_sdp.dart`, pura e idempotente como `tuneOpus`, con los parámetros de AC7. Se aplica a la oferta (Dart, antes de `setLocal`) y a la respuesta (el receptor, antes de `setLocalDescription`). `tuneOpus` de la voz no cambia.
- **Recepción nativa en estéreo (canal `frecu/share_audio`, métodos de recepción).** Por cada `share_offer`, Dart llama a `receiveOffer(peerId, sdp, iceServers)`; lo nativo crea un enlace de solo recepción en su segunda fábrica, aplica `tuneOpusMusic` a la respuesta (la recibe ya ajustada desde Dart con `setLocalAnswer`) y emite `ice`. `setVolume(v)` fija la ganancia de salida. Se cierra con `share_audio` `active: false`, `peer_left` o al salir. En Android vive en `FrecuShareAudio.kt` (fábrica de recepción con `setUseStereoOutput(true)`, sin `AudioRecord`). En iOS, en `ShareAudioReceiver.swift`: fábrica con un `RTCAudioDevice` propio cuyo `playout` lee los tramos estéreo de WebRTC y los reproduce con un `AVAudioPlayerNode` en el `AVAudioEngine`, sin tocar la sesión de la voz. `SharedAudioReceiverDataSource` en Dart solo envuelve el canal.
- **Feature `lib/features/share_audio/`.** Clean Architecture, como `location`.
  - `domain`: la entidad `AudioShare` (freezed: `sharerId`, `mine`, `startedAt`) y el repositorio `ShareAudioRepository`.
  - `domain/usecases/shared_audio_volume.dart`: la regla pura `sharedAudioVolume(volume, muted, someoneSpeaking)`. Devuelve `muted ? 0 : volume × (someoneSpeaking ? 0.25 : 1)`. La entrada en 1 s también es pura (`fadeIn(t)`).
  - `data`: `share_audio_capture_datasource.dart` (canal), `shared_audio_receiver_datasource.dart` y `share_audio_repository_impl.dart`. El repositorio escucha la señalización, abre y cierra los enlaces, aplica el volumen y la regla de una persona a la vez, y reacciona a la reconexión y a la salida.
  - `presentation`: `share_audio_provider.dart` (`@riverpod` `Notifier`), `share_audio_sheet.dart` y `shared_audio_strip.dart` (franja propia o ajena).
- **Pantalla de la frecu.**
  - `RoomHeader` pierde `RoomNoteChip` (se borra la clase; `RoomNoteName` queda para la hoja de invitar y la frecu cerrada) y gana `onShareAudio`, nulo cuando no se admite.
  - `RoomPage` pone la franja entre la malla y los controles.
  - `MicControlSection` recibe `compact` y escala el núcleo PTT a 0,76 con `Transform.scale` dentro de una caja de alto reducido.
  - `RoomMesh` recibe `sharingPeerId` para la línea bajo el nombre.
  - La isla (`RoomStatusIsland`) y la notificación suman el estado de compartir.
- **Íconos.** `FrIcons.cast`, `music`, `stop` y `volOff`, con los trazos del prototipo.

## Cortes

- C1: Cabecera sin la tarjeta de la nota (`room_header.dart` sin `RoomNoteChip`, y las pruebas que la buscaban: `room_flow_test.dart`, `ip_join_note_test.dart`, `new_room_note_test.dart`)
  - ac: AC1
- C2: Protocolo del audio compartido y Opus de música (`share_audio`, `share_offer`, `share_answer`, `share_ice` en `signaling_message.dart`; enrutado y arbitraje de una persona a la vez en `signaling_server_routing.dart` y `signaling_server_datasource.dart`; `room_repository_messages.dart`; `tuneOpusMusic` en `opus_sdp.dart`; sus pruebas y `docs/protocolo.md`)
  - ac: AC6, AC7
- C3: Captura y recepción nativas en Android: segunda fábrica de envío sin micrófono, fábrica de recepción con salida estéreo de música y servicio `mediaProjection` (`FrecuShareAudio.kt`, `MainActivity.kt`, `FrecuRoomService.kt`, `AndroidManifest.xml`, `foreground_service_datasource.dart`, `docs/plataforma.md`, `docs/tiendas.md`)
  - ac: AC5, AC8, AC18
- C4: Feature `share_audio` sin pantalla, depende de C2 y C3 (dominio con `AudioShare`, `ShareAudioRepository` y `sharedAudioVolume`; canal de captura, receptor que envuelve el canal nativo y repositorio con una a la vez, reconexión y volumen; sus pruebas y `docs/audio.md`)
  - ac: AC6, AC7, AC11, AC12, AC14, AC15
- C6: Recepción en estéreo en iOS, depende de C2 (`ios/Runner/ShareAudioReceiver.swift` con la segunda fábrica y el `RTCAudioDevice` sobre `AVAudioEngine`, registro del canal `frecu/share_audio` en `AppDelegate.swift`, y `docs/audio.md`)
  - ac: AC10, AC11, AC18
- C5: Íconos y textos del audio compartido (`FrIcons.cast`, `music`, `stop` y `volOff` con los trazos del prototipo, sin sumarlos a `FrIcons.values`; variante `FrIconButtonVariant.muted` para el botón apagado que sigue abriendo la hoja; espacio `shareAudio` en slang es y en)
  - ac: AC17
- C7: Provider, hoja y franjas del audio compartido, depende de C4 y C5 (`SharedAudio` de presentación con `keepAlive`, escuchado al entrar a la frecu; `shareAudioAvailableProvider` que solo crea el repositorio en Android o iOS; `SharedAudioClock` para «mm:ss»; `share_audio_sheet.dart` y `shared_audio_strip.dart` propia y ajena, con sus pruebas)
  - ac: AC3, AC4, AC9, AC10, AC11
  - depends: C4, C5
- C8: Pantalla de la frecu con el audio compartido, depende de C1 y C7 (cuarto botón de la cabecera, `RoomPage` con la franja y el aviso, PTT al 76 %, «Comparte audio» en la malla, isla, notificación con «Detener» y su subtítulo; `share_audio_ui_test.dart` en `test/features/room/presentation/` y `room_notification_test.dart`)
  - ac: AC2, AC9, AC10, AC13, AC16, AC17
  - depends: C1, C7

## Riesgos

- R1: Al capturar, un segundo `AudioRecord` del micrófono podría silenciar la voz o captar silencio por la política de captura concurrente de Android 10 o más. Mitigación: la segunda fábrica no abre el micrófono (`setAudioRecordEnabled(false)`, A1), y solo existe el `AudioRecord` de captura de reproducción, que no es del micrófono. Verificar en el Samsung que, mientras se comparte, la voz de quien comparte se oye en otro teléfono, en PTT y en micrófono abierto.
- R2: Si `onBuffer` no marca el ritmo (A2), el hilo de captura giraría sin pausa y saturaría la CPU, o el audio saldría acelerado. Mitigación: lectura bloqueante de un tramo exacto de 10 ms. Verificar en teléfono real el uso de CPU y que el audio no se acelera ni se corta durante 10 minutos.
- R3: El procesado de audio de WebRTC podría pasar el audio a mono o seguir activo pese a las restricciones. Mitigación: las restricciones `goog*` en `false` y sin AEC ni NS por hardware. Verificar con `getStats` (canales y bitrate ≈ 96 kbps) y de oído con música.
- R4: El permiso de MediaProjection y el tipo de servicio cambian entre Android 10, 14 y 15 (A5). Si el tipo falta, Android 14 cierra la app con `SecurityException`. Mitigación: subir el servicio a `mediaProjection` justo después del permiso y antes de `getMediaProjection`, y atrapar el fallo como «no se pudo compartir». Verificar en el Samsung y, si hay uno, en un Android 10 a 13.
- R5: Google Play pide declarar el tipo `mediaProjection` con un video. Queda anotado en `docs/tiendas.md` como pendiente antes de enviar.
- R6: El usuario pidió estéreo real al escuchar (A3). Si la salida propia en iOS no convive con la sesión `playAndRecord` de la voz (VPIO), el audio podría salir en mono, cortarse o cambiar la ruta. Mitigación: `AVAudioEngine` en la misma sesión, sin reactivarla ni cambiar su categoría. Verificar en un iPhone con audífonos Bluetooth y altavoz, y con una canción de prueba con canales izquierdo y derecho distintos.
- R9: La música que suena por el altavoz de quien escucha no entra en la referencia de la cancelación de eco de la voz, porque sale por otra fábrica. Con micrófono abierto y altavoz, la frecu podría devolverla a los demás. Mitigación: el aviso actual de micrófono abierto con altavoz sugiere audífonos, y la bajada al 25 % mientras alguien habla reduce el eco. Verificar en teléfonos reales; si molesta, silenciar el micrófono abierto de quien escucha por altavoz mientras haya audio compartido sería otro cambio.
- R10: En Android la salida de música (`USAGE_MEDIA`) sigue el volumen de multimedia y no el de llamada, y con `MODE_IN_COMMUNICATION` algunos teléfonos la mandan por otra ruta. Verificar en el Samsung que suena por la misma salida que la voz (altavoz, auricular y Bluetooth).
- R7: T1 cambia pruebas ya aprobadas (`room_flow_test.dart`, `ip_join_note_test.dart` y `new_room_note_test.dart`) porque se quita la tarjeta que buscan. El usuario tiene que desbloquearlas.
- R8: Las pruebas de la frecu usan el puerto 47800: si una frecu sigue abierta en un simulador iOS, fallan sin que sea por este cambio.

## Cierre

### Resumen

Una persona con Android 10 o más comparte con su frecu lo que suena en su teléfono (el navegador, un video, un juego) con el cuarto botón de la cabecera. Android pide permiso cada vez (MediaProjection) y la captura (AudioPlaybackCapture) viaja en un enlace WebRTC aparte, de una segunda fábrica nativa que no abre el micrófono ni pasa por el procesado de voz, en Opus estéreo a 96 kbps (C3, C2). Quien escucha, en Android o en iPhone, lo recibe con otra fábrica nativa de solo recepción y salida estéreo propia (C3, C6). El anfitrión arbitra que comparta una persona a la vez (C2). La lógica en Dart (C4) abre y cierra los enlaces, se detiene con «Detener», con el aviso de Android, con la notificación o al salir, pausa al reconectar, vuelve a anunciarse con el `welcome` y aplica volumen propio, silencio, bajada al 25 % mientras alguien habla y entrada en 1 s. La pantalla (C5, C7, C8) suma la hoja, las franjas propia y ajena, la isla, la leyenda en la malla, el aviso de inicio, el botón de hablar al 76 % con la franja y «Detener» en la notificación. La cabecera perdió la tarjeta de la nota (C1). Con todo develop incorporado pasan `flutter analyze` y las 1399 pruebas.

### Desviaciones

- El cambio empezó como estándar; `propose` lo rechazó por tamaño (29 archivos, 5 módulos) y pasó a épica.
- El usuario pidió estéreo real al escuchar: la recepción pasó de flutter_webrtc (salida mono) a fábricas nativas con salida estéreo, y se sumó C6 para iOS.
- C5 salió con 4 módulos y se partió en C5 (íconos y textos), C7 (provider, hoja y franjas) y C8 (pantalla de la frecu), revisión 3.
- C3: la prueba aprobada `platform_manifest_test.dart` esperaba `microphone|location`; con el usuario se abortó la incorporación y un ajuste (T5) la llevó a `microphone|location|mediaProjection`.
- C7 añadió AC19 (el estado escucha desde que se lee y fuera de Android o iOS no abre el canal), «Detener» en la hoja si ya se comparte, y mover el deslizador reactiva el audio silenciado.
- Fuera de la épica, otro cambio (`20261111-tarjeta-de-la-nota-fuera-de-la-cabecera-de-la`, 8af2861) devolvió la tarjeta de la nota a la esquina inferior izquierda de la malla.

### Decisiones

- Pista aparte y no mezcla en la voz: el usuario quería «full calidad»; la mezcla rompía PTT, estéreo y volumen propio.
- La fábrica de envío usa `setAudioRecordEnabled(false)` y escribe la captura en `onBuffer`, con lecturas bloqueantes de 10 ms que marcan el ritmo.
- La versión del protocolo no cambia (`v=1`): los mensajes `share_*` son aditivos.
- El contrato del canal `frecu/share_audio` se fijó antes de los cortes paralelos y está en `docs/plataforma.md`.

### Pendientes

- Probar en teléfonos reales: permiso, voz intacta, CPU y ritmo, estéreo a ~96 kbps, misma salida que la voz, reconexión y traspaso, pantalla en 360 × 640 y la notificación (P207, P209, P214, P217, P220, P238, P253, P254).
- En iPhone, Bluetooth HFP y auricular suenan en mono (P211); ver si la VPIO baja el audio compartido (P210).
- Grabar el video de Google Play del tipo `mediaProjection` (P218).
