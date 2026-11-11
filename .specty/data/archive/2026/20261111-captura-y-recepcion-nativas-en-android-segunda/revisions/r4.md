---
kind: standard
epic: 20261111-compartir-el-audio-del-telefono-en-android
slice: C3
---

# Captura y recepción nativas en Android: segunda fábrica de envío sin micrófono, fábrica de recepción con salida estéreo de música y servicio `mediaProjection` (`FrecuShareAudio.kt`, `MainActivity.kt`, `FrecuRoomService.kt`, `AndroidManifest.xml`, `foreground_service_datasource.dart`, `docs/plataforma.md`, `docs/tiendas.md`)

## Objetivo

La parte nativa de Android para compartir el audio del teléfono: pedir el permiso de Android, pasar el servicio de la frecu a `mediaProjection`, captar el audio de medios y juegos sin abrir el micrófono otra vez y enviarlo por enlaces WebRTC propios, y recibir el audio compartido de otra persona en estéreo de música. Todo por el canal `frecu/share_audio`, con el contrato que usan C4 (Dart) y C6 (iOS).

## Fuera de alcance

- La feature `share_audio` en Dart (C4): este corte no llama al canal desde Dart.
- La pantalla, la hoja, las franjas y el botón «Detener» de la notificación (C5): aquí solo existe la acción `stopShare` y su manejo nativo.
- La recepción en iOS (C6).
- Pruebas automáticas de Kotlin: se verifica compilando y a mano en teléfono.
- Bajar el audio compartido mientras alguien habla: lo hace Dart con `setVolume` (C4).

## Supuestos

- A1: libwebrtc 150.7871.04 deja crear otras `PeerConnectionFactory` en el mismo proceso. Con `setAudioRecordEnabled(false)` su `JavaAudioDeviceModule` no abre el micrófono y su hilo de captura llama a `AudioBufferCallback.onBuffer` con el búfer en ceros, donde se escriben las muestras de la captura (supuesto A1 de la épica, visto en el bytecode del AAR).
  - impacto: alto
- A2: Una lectura bloqueante de 10 ms del `AudioRecord` de captura dentro de `onBuffer` marca el ritmo del hilo de captura; sin captura, `onBuffer` duerme 10 ms para no girar sin pausa.
  - impacto: alto
- A3: `org.webrtc.AudioTrack.setVolume(v)` en la pista remota es la ganancia de salida del audio compartido (0..1 baja; 1 es la ganancia original) y no toca las voces, que van por la fábrica de flutter_webrtc.
- A4: Cuando se comparte, la voz ya inicializó flutter_webrtc (`PeerConnectionFactory.initialize`). Si no, `FrecuShareAudio` lo inicializa sin pruebas de campo.
- A5: En Android 14 o más hay que pasar el servicio a `mediaProjection` después de que la persona acepta y antes de `getMediaProjection`; en Android 10 a 13 vale el mismo orden.
  - impacto: alto

## Criterios de aceptación

- AC5: CUANDO Dart llama a `start` ENTONCES Android muestra su diálogo de grabación o transmisión. CUANDO se cancela ENTONCES `start` devuelve `false` y la frecu sigue igual. CUANDO se acepta ENTONCES el servicio de la frecu pasa a primer plano también con el tipo `mediaProjection`, empieza la captura del audio de medios y juegos del teléfono (sin el audio de Frecu) y `start` devuelve `true`. CUANDO el sistema detiene la proyección o se toca la acción `stopShare` de la notificación ENTONCES la captura se detiene, el servicio deja el tipo `mediaProjection` y llega el evento `{type: stopped}`.
  - test: manual
- AC8: CUANDO se capta el audio compartido ENTONCES va sin cancelación de eco, sin supresión de ruido, sin control de ganancia ni paso alto, sin la cadena del viento, la ecualización ni el limitador, con entrada estéreo a 48 kHz y sin abrir el micrófono por segunda vez; la voz de quien comparte se sigue oyendo igual en los demás teléfonos.
  - test: manual
- AC18: CUANDO Android recibe audio compartido (`createAnswer`) ENTONCES suena en estéreo de música (`USAGE_MEDIA`, `CONTENT_TYPE_MUSIC`, salida estéreo a 48 kHz) por la misma salida que la frecu, con la ganancia de `setVolume`, mientras las voces siguen por su camino de siempre.
  - test: manual

## Diseño

- **Contrato del canal** (exacto, lo usan C4 y C6; se documenta en `docs/plataforma.md`):
  - MethodChannel `frecu/share_audio`; EventChannel `frecu/share_audio/events`, cada evento un mapa con `type`.
  - `supported` → bool (`SDK_INT >= 29`).
  - Envío: `start` → bool (`true` con el permiso concedido y la captura en marcha; `false` si se canceló o no se pudo); `createOffer {peerId, iceServers}` → sdp sin ajustar; `setLocalOffer {peerId, sdp}`; `setRemoteAnswer {peerId, sdp}`; `setSending {enabled}`; `stop`.
  - Recepción: `createAnswer {peerId, sdp, iceServers}` → sdp de respuesta sin ajustar; `setLocalAnswer {peerId, sdp}`; `setVolume {volume}` (0..1).
  - Comunes: `addIce {peerId, candidate, sdpMid, sdpMLineIndex}`; `closePeer {peerId}`.
  - `iceServers`: lista de `{urls, username?, credential?}` (`urls` lista o texto), como la voz.
  - Eventos: `{type: ice, peerId, candidate, sdpMid, sdpMLineIndex}`, `{type: level, value}` (0..1, ~10 por s), `{type: stopped}`.
- **`FrecuShareAudio.kt`** (objeto, instalado en `MainActivity` con el plugin de flutter_webrtc del motor, como `WindFilter`):
  - `start`: `createScreenCaptureIntent` (en Android 14 o más con `MediaProjectionConfig.createConfigForDefaultDisplay()`) con `startActivityForResult`; `MainActivity.onActivityResult` se lo pasa. Con el permiso: `FrecuRoomService.setMediaProjection(true)`, `getMediaProjection`, `registerCallback` (su `onStop` detiene y avisa `stopped`) y un `AudioRecord` con `AudioPlaybackCaptureConfiguration` (`USAGE_MEDIA`, `USAGE_GAME`, `USAGE_UNKNOWN`, sin el uid de Frecu), PCM 16 bits estéreo a 48 kHz.
  - Fábrica de envío: `JavaAudioDeviceModule` con `setUseStereoInput(true)`, `setSampleRate(48000)`, sin AEC ni NS por hardware, `setAudioBufferCallback` que lee 10 ms bloqueantes de la captura en el búfer (y mide el nivel en dBFS, de −60 a 0 → 0..1, cada 100 ms) y `setAudioRecordEnabled(false)`. Una sola `AudioSource` con `googEchoCancellation`, `googAutoGainControl`, `googNoiseSuppression` y `googHighpassFilter` en `false`, y su pista con `AudioProcessingOptions.raw()`. Sin `AudioProcessingFactory` propia, así que no pasa por `WindFilter`.
  - Cada `createOffer` crea un enlace con un transceptor de solo envío de esa pista; `setSending` habilita o deshabilita la pista; `stop` cierra los enlaces de envío, la captura, la proyección, la fábrica y devuelve el servicio a sus tipos.
  - Fábrica de recepción (perezosa, se suelta con el último enlace): `JavaAudioDeviceModule` con `setUseStereoOutput(true)`, `setSampleRate(48000)`, `AudioAttributes` `USAGE_MEDIA`/`CONTENT_TYPE_MUSIC` y `setAudioRecordEnabled(false)` (con un `onBuffer` que solo duerme 10 ms por si acaso). `createAnswer` aplica la oferta remota y devuelve la respuesta; la pista remota recibe el volumen guardado.
  - Las dos fábricas usan el `HotspotNetworkDetector` global, así que salen también por la zona Wi-Fi.
  - Las respuestas al canal y los eventos van al hilo principal.
- **`FrecuRoomService.kt`**: `setMediaProjection(active)` suma o quita `FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION` y vuelve a pasar a primer plano; devuelve si quedó con ese tipo. Si Android no deja la ubicación, sigue con el micrófono y la proyección. El botón `stopShare` lo atiende lo nativo (`onStopShare`), sin pasar por Dart. Al parar el servicio, también para la captura.
- **`AndroidManifest.xml`**: `FOREGROUND_SERVICE_MEDIA_PROJECTION` y `foregroundServiceType="microphone|location|mediaProjection"`.
- **Dart**: `RoomNotificationAction.stopShare` (id del botón «Detener» que pondrá C5) en `foreground_service_datasource.dart`; `room_notification.dart` solo le suma su `case` vacío para que el `switch` siga completo.

## Archivos

- crear android/app/src/main/kotlin/com/frecu/frecu/FrecuShareAudio.kt — canal, captura, fábricas de envío y recepción
- modificar android/app/src/main/kotlin/com/frecu/frecu/MainActivity.kt — instalar el canal y pasarle el resultado del permiso
- modificar android/app/src/main/kotlin/com/frecu/frecu/FrecuRoomService.kt — tipo `mediaProjection` y acción `stopShare`
- modificar android/app/src/main/AndroidManifest.xml — permiso y tipo de servicio `mediaProjection`
- modificar lib/features/room/data/datasources/foreground_service_datasource.dart — acción `stopShare`
- modificar lib/features/room/presentation/pages/room_notification.dart — `case` de `stopShare` en el `switch`
- modificar docs/plataforma.md — contrato del canal, permiso y tipo de servicio
- modificar docs/tiendas.md — declaración y video del tipo `mediaProjection`
- modificar test/platform/platform_manifest_test.dart — la prueba aprobada espera `microphone|location|mediaProjection` (AC5)

## Tareas

- [x] T1: Servicio con tipo `mediaProjection` y acción `stopShare`
  - files: android/app/src/main/kotlin/com/frecu/frecu/FrecuRoomService.kt, android/app/src/main/AndroidManifest.xml, lib/features/room/data/datasources/foreground_service_datasource.dart, lib/features/room/presentation/pages/room_notification.dart
  - ac: AC5
  - verify: flutter test test/features/room/data/foreground_service_datasource_test.dart test/features/room/presentation/room_notification_test.dart
- [x] T2: Captura del audio del teléfono y fábrica de envío sin micrófono
  - files: android/app/src/main/kotlin/com/frecu/frecu/FrecuShareAudio.kt, android/app/src/main/kotlin/com/frecu/frecu/MainActivity.kt
  - ac: AC5, AC8
  - verify: flutter build apk --debug
- [x] T3: Fábrica de recepción con salida estéreo de música
  - files: android/app/src/main/kotlin/com/frecu/frecu/FrecuShareAudio.kt
  - ac: AC18
  - verify: flutter build apk --debug
- [x] T4: Documentar el canal y la declaración de tiendas
  - files: docs/plataforma.md, docs/tiendas.md
  - ac: AC5, AC8, AC18
  - verify: flutter analyze
- [x] T5: La prueba del manifiesto espera el tipo `mediaProjection` del servicio
  - files: test/platform/platform_manifest_test.dart
  - ac: AC5
  - verify: flutter test test/platform/platform_manifest_test.dart
  - type: fix

## Riesgos

- R1: Un segundo `AudioRecord` del micrófono podría silenciar la voz. Mitigación: la fábrica de envío no abre el micrófono (A1); solo existe la captura de reproducción. Verificar en el Samsung que la voz de quien comparte se oye en PTT y en micrófono abierto.
- R2: Si `onBuffer` no marca el ritmo (A2), el hilo giraría sin pausa o el audio saldría acelerado. Mitigación: lectura bloqueante de 10 ms exactos y 10 ms de espera sin captura. Verificar CPU y que no se acelera ni se corta en 10 minutos.
- R3: El procesado de WebRTC podría seguir activo o pasar a mono. Mitigación: restricciones `goog*` en `false`, `AudioProcessingOptions.raw()` y sin AEC ni NS por hardware. Verificar con `getStats` y con música.
- R4: Si el tipo `mediaProjection` falta, Android 14 cierra con `SecurityException`. Mitigación: subir el servicio justo después del permiso, atrapar el fallo, soltar todo y devolver `false`. Verificar en el Samsung y, si hay uno, en Android 10 a 13.
- R9: La música que suena por el altavoz de quien escucha no entra en la referencia de eco de la voz. Mitigación de la épica (aviso de audífonos y bajada al 25 %); verificar en teléfonos.
- R10: `USAGE_MEDIA` sigue el volumen de multimedia y, con `MODE_IN_COMMUNICATION`, algunos teléfonos lo mandan por otra ruta. Verificar en el Samsung con altavoz, auricular y Bluetooth.
- R11: Sin permiso de micrófono, Android no deja crear la captura de reproducción: `start` devuelve `false`.

## Cierre

### Resumen

Android ya capta y recibe el audio compartido por el canal `frecu/share_audio` con el contrato de la épica. `FrecuShareAudio.kt` pide el permiso, sube `FrecuRoomService` a `mediaProjection`, capta medios y juegos (sin el audio de Frecu) y envía con una fábrica propia sin micrófono ni procesado de voz. `ShareAudioReceiver.kt` recibe con una fábrica de solo recepción en estéreo de música. El botón `stopShare` de la tarjeta lo atiende lo nativo. Compila (`flutter build apk --debug`); AC5, AC8 y AC18 quedan para verificar en teléfonos.

### Desviaciones

- T5 (ajuste): al incorporar develop falló la prueba aprobada `platform_manifest_test.dart`, que esperaba `microphone|location`; con permiso del usuario ahora espera `microphone|location|mediaProjection`, como exige AC5.

- `FrecuShareAudio.kt` pasaba de 500 líneas: la recepción va en `ShareAudioReceiver.kt` y las piezas comunes de los enlaces (SDP, observador, ICE, inicialización) en `ShareAudioLinks.kt` (solicitud de alcance S1).
- Para no pasar del límite de complejidad, `_onAction` de `room_notification.dart` saca el SOS a `_dismissSos` y junta `leave` con `stopShare` en un solo `case`.
- No se añadió prueba de Dart para `stopShare`: `foreground_service_datasource_test.dart` es una prueba aprobada fuera del alcance.

### Decisiones

- `start` devuelve `false` también cuando falla (sin servicio, sin el tipo `mediaProjection` o sin permiso de micrófono), no solo al cancelar; así el contrato sigue siendo un bool.
- `stop` llamado desde Dart no emite `stopped`; sí lo emiten el `onStop` de la proyección, el botón `stopShare` y el fin del servicio.
- El nivel (`level`) es el RMS de la captura de −60 a 0 dBFS llevado a 0..1, cada 100 ms.
- El volumen se aplica con `AudioTrack.setVolume` sobre la pista recibida (ganancia de esa pista, sin tocar las voces).
- Si WebRTC no estaba inicializado, `ShareAudioLinks` lo inicializa sin pruebas de campo.

### Pendientes

- Verificar en el Samsung AC5 (diálogo, cancelar, aceptar, `stopped` al detener desde Android o la tarjeta), AC8 (voz de quien comparte intacta en PTT y abierto, CPU y ritmo 10 min, `getStats` estéreo ≈ 96 kbps) y AC18 (estéreo real y misma salida que la voz con altavoz, auricular y Bluetooth).
- Grabar el video de Google Play del tipo `mediaProjection`.
