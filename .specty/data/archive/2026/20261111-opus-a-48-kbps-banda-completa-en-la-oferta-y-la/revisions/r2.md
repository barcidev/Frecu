---
kind: standard
epic: 20261111-ecualizar-la-voz-antes-de-enviarla
slice: C1
---

# Opus a 48 kbps banda completa en la oferta y la respuesta (`opus_sdp.dart` con `tuneOpus`, sus pruebas, aplicado en `peer_connection_datasource.dart`, y `docs/protocolo.md`)

## Objetivo

Cada enlace de voz pide a Opus banda completa a ~48 kbps, con corrección de errores en banda y mono, para que la voz llegue más clara. Se hace reescribiendo el `a=fmtp` de Opus en la oferta y la respuesta locales antes de fijarlas y enviarlas.

## Fuera de alcance

- Ecualización y limitador nativos (cortes C2 y C3 de la épica).
- Otros parámetros de Opus (DTX, `ptime`, estéreo real) y otros códecs.
- Tocar la descripción remota que llega del otro teléfono.

## Supuestos

- A1: libwebrtc acepta cambiar el `a=fmtp` de Opus de la descripción local antes de `setLocalDescription`, y cada lado codifica según el fmtp de la descripción del otro: si los dos piden 48 kbps en la suya, las dos direcciones van a 48 kbps.
  - impacto: alto
- A2: Opus aparece en el SDP como `a=rtpmap:<pt> opus/48000/2` (el nombre del códec puede venir en otra caja); su payload type no es fijo.
- A3: En la malla de hasta 6 personas, 48 kbps por enlace (≈ 240 kbps de subida) cabe en la red local y en el modo internet con TURN.

## Criterios de aceptación

- AC1: CUANDO se crea una oferta o una respuesta con Opus ENTONCES la descripción local y la que se envía llevan en el `a=fmtp` de Opus `maxaveragebitrate=48000`, `maxplaybackrate=48000`, `useinbandfec=1` y `stereo=0`, conservan los demás parámetros y no cambian otros códecs ni los saltos de línea.
- AC2: CUANDO el SDP trae Opus sin línea `a=fmtp` ENTONCES se añade una tras su `a=rtpmap`; CUANDO no trae Opus ENTONCES queda igual; aplicarlo dos veces da lo mismo que una.

## Diseño

- `lib/features/room/data/datasources/opus_sdp.dart`: `const opusVoiceParams` (mapa ordenado `maxaveragebitrate=48000`, `maxplaybackrate=48000`, `useinbandfec=1`, `stereo=0`) y `String tuneOpus(String sdp)`, función pura:
  - Detecta el salto de línea del SDP (`\r\n` si aparece, si no `\n`) y conserva el final del texto tal cual.
  - Busca los payload types de Opus en las líneas `a=rtpmap:<pt> opus/48000…` (sin distinguir mayúsculas en el nombre).
  - Para cada uno, en su `a=fmtp:<pt> <params>` fusiona `opusVoiceParams`: los existentes con la misma clave se sobrescriben en su sitio, los demás se conservan en su orden y los que faltan se añaden al final. Si no hay `a=fmtp:<pt>`, añade `a=fmtp:<pt> maxaveragebitrate=48000;maxplaybackrate=48000;useinbandfec=1;stereo=0` justo tras su `a=rtpmap`.
  - Sin Opus devuelve el mismo texto. Es idempotente.
- `PeerConnectionDataSource`: en `connectToPeer` y `_handleOffer`, tras `createOffer`/`createAnswer`, construye `RTCSessionDescription(tuneOpus(sdp), type)`, la fija con `setLocalDescription` y envía esa misma por señalización.

## Archivos

- crear lib/features/room/data/datasources/opus_sdp.dart — `opusVoiceParams` y `tuneOpus`.
- crear test/features/room/data/opus_sdp_test.dart — fusión del fmtp, línea añadida, sin Opus, saltos de línea e idempotencia (AC1, AC2).
- modificar lib/features/room/data/datasources/peer_connection_datasource.dart — aplica `tuneOpus` a la oferta y la respuesta antes de fijarlas y enviarlas.
- crear test/features/room/data/opus_negotiation_test.dart — la oferta y la respuesta locales y enviadas llevan el fmtp de Opus (AC1).
- modificar docs/protocolo.md — Opus a 48 kbps banda completa en la sección WebRTC.

## Tareas

- [x] T1: `tuneOpus`, función pura que fija el fmtp de Opus
  - files: lib/features/room/data/datasources/opus_sdp.dart, test/features/room/data/opus_sdp_test.dart
  - ac: AC1, AC2
  - verify: flutter test test/features/room/data/opus_sdp_test.dart
- [x] T2: La oferta y la respuesta locales y enviadas pasan por `tuneOpus`
  - files: lib/features/room/data/datasources/peer_connection_datasource.dart, test/features/room/data/opus_negotiation_test.dart
  - ac: AC1
  - verify: flutter test test/features/room/data/opus_negotiation_test.dart test/features/room/data/peer_connection_datasource_test.dart test/features/room/data/voice_mesh_test.dart
- [x] T3: Documentar Opus a 48 kbps en el protocolo
  - files: docs/protocolo.md
  - ac: AC1
  - verify: flutter analyze

## Riesgos

- R1: Un SDP reescrito mal haría fallar la negociación — función pura con pruebas, solo toca líneas de Opus, conserva saltos de línea y es idempotente.
- R2: Si A1 fuera falso (libwebrtc ignora el fmtp local), el bitrate no cambiaría pero la llamada seguiría funcionando — se verifica en teléfonos reales con `getStats`.

## Cierre

### Resumen

`tuneOpus` (`opus_sdp.dart`) fija `maxaveragebitrate=48000`, `maxplaybackrate=48000`, `useinbandfec=1` y `stereo=0` en el `a=fmtp` de cada Opus (o añade la línea tras su `a=rtpmap`), conservando el resto, los saltos de línea y siendo idempotente. `PeerConnectionDataSource` la aplica a la oferta y la respuesta antes de `setLocalDescription` y envía esa misma descripción. Documentado en `docs/protocolo.md`.

### Desviaciones

- Ninguna.

### Decisiones

- Los parámetros que ya existían con la misma clave se sobrescriben en su sitio y los que faltan se añaden al final, en el orden de `opusVoiceParams`.
- Si `createOffer`/`createAnswer` devuelve un SDP nulo, la descripción pasa sin cambios.
- La descripción remota no se toca: cada lado pide 48 kbps en la suya.

### Pendientes

- Comprobar en teléfonos reales con `getStats` que las dos direcciones van a ~48 kbps (supuesto A1).
