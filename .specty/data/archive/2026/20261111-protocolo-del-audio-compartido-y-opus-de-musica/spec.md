---
kind: standard
epic: 20261111-compartir-el-audio-del-telefono-en-android
slice: C2
---

# Protocolo del audio compartido y Opus de música (`share_audio`, `share_offer`, `share_answer`, `share_ice` en `signaling_message.dart`; enrutado y arbitraje de una persona a la vez en `signaling_server_routing.dart` y `signaling_server_datasource.dart`; `room_repository_messages.dart`; `tuneOpusMusic` en `opus_sdp.dart`; sus pruebas y `docs/protocolo.md`)

## Objetivo

La señalización aprende a llevar el audio compartido: quién comparte (`share_audio`) y un enlace WebRTC aparte del de la voz (`share_offer`, `share_answer`, `share_ice`). El anfitrión deja que comparta una sola persona a la vez. `tuneOpusMusic` ajusta el Opus de ese enlace a estéreo y 96 kbps. Es la base que usan los cortes nativos (C3, C6) y la feature `share_audio` (C4).

## Fuera de alcance

- Abrir, cerrar o renegociar los enlaces del audio compartido, la captura y la recepción (cortes C3, C4 y C6).
- Reenviar `share_audio` al entrar alguien y aplicar `tuneOpusMusic` a la oferta y la respuesta: lo hace la feature `share_audio` (C4) y lo nativo (C3, C6).
- Pantalla, textos y notificación (C5).
- Cambiar `tuneOpus` de la voz, sus mensajes `offer`, `answer` e `ice` o la versión del protocolo.

## Supuestos

- A1: Una app anterior descarta un `type` que no conoce (`SignalingMessage.tryDecode` devuelve nulo), así que los mensajes nuevos no cambian `v=1`.
- A2: Opus admite `stereo=1;sprop-stereo=1;maxaveragebitrate=96000` en el `a=fmtp` de la descripción local, y cada lado codifica según el fmtp de la descripción del otro, como con la voz.
  - impacto: alto
- A3: Tras un traspaso, el nuevo anfitrión no sabe quién comparte hasta que esa persona reenvía su `share_audio`; mientras tanto, el arbitraje empieza vacío.

## Criterios de aceptación

- AC6: CUANDO alguien empieza a compartir ENTONCES envía `share_audio` con `active: true`, y el anfitrión lo reparte a los demás con su id. CUANDO otra persona ya comparte ENTONCES el anfitrión no lo reparte, y le devuelve a quien lo pidió el `share_audio` de quien comparte. Quien lo pidió detiene su captura y ve la hoja ocupada.
- AC7: CUANDO alguien comparte ENTONCES abre hacia cada persona de la frecu un enlace WebRTC aparte del de la voz, con `share_offer`, `share_answer` y `share_ice`. Su oferta y la respuesta llevan en el `a=fmtp` de Opus `stereo=1`, `sprop-stereo=1`, `maxaveragebitrate=96000`, `maxplaybackrate=48000` y `useinbandfec=1`. La voz conserva su enlace, su Opus a 48 kbps y su PTT o micrófono abierto sin cambios. Quien llega mientras se comparte recibe su propia oferta.

## Diseño

- **Alcance de los criterios.** Este corte comprueba la parte del protocolo: los mensajes, su enrutado con el id del socket, el arbitraje en el anfitrión y `tuneOpusMusic`. Detener la captura, ver la hoja ocupada y abrir los enlaces son de C4.
- **Mensajes (`signaling_message.dart`, aditivos).**
  - `SignalingMessage.shareAudio({required String peerId, required bool active})` → `SignalingShareAudioMessage`, `type: share_audio`.
  - `SignalingMessage.shareOffer({required String from, required String to, required String sdp})` → `SignalingShareOfferMessage`, `type: share_offer`.
  - `SignalingMessage.shareAnswer({from, to, sdp})` → `SignalingShareAnswerMessage`, `type: share_answer`.
  - `SignalingMessage.shareIce({from, to, candidate, String? sdpMid, int? sdpMLineIndex})` → `SignalingShareIceMessage`, `type: share_ice`.
  - Mismos nombres de campo que `talk_state`, `offer`, `answer` e `ice`.
- **Enrutado (`signaling_server_routing.dart`).** `share_offer`, `share_answer` y `share_ice` van como `offer`: solo a `to`, con `from` forzado al id del socket. Antes del `join` se ignoran. Quien recibe un tipo nuevo en los `switch` exhaustivos que no lo usan (`room_repository_messages.dart`, `voice_repository_impl.dart`, `peer_connection_signaling.dart`, `host_probe.dart`) lo nombra y no hace nada.
- **Arbitraje (`signaling_server_datasource.dart`).** El servidor guarda el `share_audio` vigente (`_sharing`, con el `peerId` forzado).
  - `active: true` sin nadie compartiendo, o de quien ya comparte: lo guarda y lo reparte a todos menos a quien lo envía.
  - `active: true` con otra persona compartiendo: no lo reparte y le envía a quien lo pidió el `_sharing` vigente.
  - `active: false` de quien comparte: lo olvida y lo reparte. De otra persona se ignora.
  - Sale quien comparte (`peer_left`, `leave` o se le acaba el lugar guardado): lo olvida; los demás ya reciben `peer_left`. Mientras se le guarda el lugar al reconectar, sigue compartiendo. `stop` lo olvida.
- **SDP (`opus_sdp.dart`).** `opusMusicParams` (`stereo=1`, `sprop-stereo=1`, `maxaveragebitrate=96000`, `maxplaybackrate=48000`, `useinbandfec=1`) y `String tuneOpusMusic(String sdp)`, pura e idempotente, con la misma fusión que `tuneOpus` (sobrescribe en su sitio, conserva el resto, añade lo que falta y la línea tras `a=rtpmap` si no hay `a=fmtp`). `tuneOpus` pasa a usar el mismo código con `opusVoiceParams` y no cambia su salida.

## Archivos

- modificar lib/features/room/data/models/signaling_message.dart — `share_audio`, `share_offer`, `share_answer` y `share_ice`.
- modificar lib/features/room/data/models/signaling_message.freezed.dart — regenerado por build_runner.
- modificar lib/features/room/data/models/signaling_message.g.dart — regenerado por build_runner.
- modificar lib/features/room/data/datasources/signaling_server_routing.dart — enrutado con el id del socket y arbitraje de `share_audio`.
- modificar lib/features/room/data/datasources/signaling_server_datasource.dart — guarda y olvida el `share_audio` vigente.
- modificar lib/features/room/data/repositories/room_repository_messages.dart — nombra los tipos nuevos en su `switch`.
- modificar lib/features/room/data/repositories/voice_repository_impl.dart — nombra los tipos nuevos en su `switch`: la voz no los usa.
- modificar lib/features/room/data/datasources/peer_connection_signaling.dart — nombra los tipos nuevos en su `switch`: la voz no los usa.
- modificar lib/features/room/data/datasources/host_probe.dart — nombra los tipos nuevos en su `switch`.
- crear test/features/room/data/share_audio_signaling_test.dart — JSON de los mensajes nuevos y enrutado con el id del socket (AC6, AC7).
- crear test/features/room/data/share_audio_arbitration_test.dart — una persona a la vez en el anfitrión (AC6).
- modificar lib/features/room/data/datasources/opus_sdp.dart — `opusMusicParams` y `tuneOpusMusic`.
- crear test/features/room/data/opus_music_sdp_test.dart — fmtp de música, línea añadida, idempotencia y voz sin cambios (AC7).
- modificar docs/protocolo.md — tabla de mensajes, sección del audio compartido y Opus de música.

## Tareas

- [x] T1: Mensajes del audio compartido y su enrutado con el id del socket
  - files: lib/features/room/data/models/signaling_message.dart, lib/features/room/data/models/signaling_message.freezed.dart, lib/features/room/data/models/signaling_message.g.dart, lib/features/room/data/datasources/signaling_server_routing.dart, lib/features/room/data/repositories/room_repository_messages.dart, lib/features/room/data/repositories/voice_repository_impl.dart, lib/features/room/data/datasources/peer_connection_signaling.dart, lib/features/room/data/datasources/host_probe.dart, test/features/room/data/share_audio_signaling_test.dart
  - ac: AC6, AC7
  - verify: flutter test test/features/room/data/share_audio_signaling_test.dart test/features/room/data/signaling_message_test.dart test/features/room/data/signaling_access_test.dart test/features/room/data/signaling_server_test.dart
- [x] T2: Una persona a la vez: el anfitrión arbitra `share_audio`
  - files: lib/features/room/data/datasources/signaling_server_routing.dart, lib/features/room/data/datasources/signaling_server_datasource.dart, test/features/room/data/share_audio_arbitration_test.dart
  - ac: AC6
  - verify: flutter test test/features/room/data/share_audio_arbitration_test.dart test/features/room/data/share_audio_signaling_test.dart
- [x] T3: `tuneOpusMusic`, Opus estéreo a 96 kbps
  - files: lib/features/room/data/datasources/opus_sdp.dart, test/features/room/data/opus_music_sdp_test.dart
  - ac: AC7
  - verify: flutter test test/features/room/data/opus_music_sdp_test.dart test/features/room/data/opus_sdp_test.dart
- [x] T4: Documentar el protocolo del audio compartido
  - files: docs/protocolo.md
  - ac: AC6, AC7
  - verify: flutter analyze

## Riesgos

- R1: Si A2 fuera falso, el audio compartido llegaría en mono o a menos bitrate, pero conectaría igual. Se verifica en teléfonos reales con `getStats` (C3, C6).
- R2: Tras un traspaso, dos personas podrían compartir a la vez hasta que quien compartía reenvíe su `share_audio` (A3). Queda anotado para C4: reenviarlo también al volver a la frecu.
- R3: Las pruebas de señalización usan sockets locales: si una frecu sigue abierta en un simulador iOS en el 47800, las de la frecu pueden fallar sin culpa del cambio.

## Cierre

### Resumen

`signaling_message.dart` suma `share_audio` (`peerId`, `active`), `share_offer`, `share_answer` y `share_ice` (con los campos de `offer`, `answer` e `ice`), aditivos en `v=1`. El servidor enruta los `share_*` solo a su destino y reparte `share_audio` a los demás, siempre con el id del socket, y arbitra que comparta una persona a la vez: a otra que lo pide le devuelve el `share_audio` vigente. `opus_sdp.dart` suma `opusMusicParams` y `tuneOpusMusic`. Documentado en `docs/protocolo.md`.

### Desviaciones

- El enrutado se partió en `_routeDirect` (a una persona) y `_routeToOthers` (a todos menos quien envía) para que `_routeFrom` no pasara de 50 líneas; `_routeFrom` sigue nombrando cada mensaje.
- El arbitraje tuvo su propia tarea y su propia prueba (`share_audio_arbitration_test.dart`), para que T1 no tocara más archivos.

### Decisiones

- Un `active: false` de quien no comparte se ignora y no se reparte.
- Quien comparte sigue compartiendo mientras se le guarda el lugar al reconectar; sale del arbitraje con `peer_left`, `leave`, el fin del lugar guardado o al parar el servidor.
- El anfitrión no avisa `share_audio` `active: false` cuando sale quien comparte: los demás lo quitan con el `peer_left`.
- `tuneOpus` y `tuneOpusMusic` comparten la fusión del fmtp (`_tune`); la salida de `tuneOpus` no cambia.

### Pendientes

- C4 debería reenviar el `share_audio` de quien comparte también al volver a la frecu (`welcome` tras reconexión o traspaso), para que un nuevo anfitrión lo sepa (supuesto A3).
- Verificar en teléfonos reales con `getStats` que el audio compartido va en estéreo a ~96 kbps (supuesto A2, cortes C3 y C6).
