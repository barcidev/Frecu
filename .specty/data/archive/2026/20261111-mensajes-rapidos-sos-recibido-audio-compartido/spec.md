---
kind: standard
epic: 20261111-invitado-web
slice: C6
---

# Mensajes rápidos, SOS recibido, audio compartido con volumen propio y «Compartir enlace»

## Objetivo

En la sala del navegador, el invitado web envía y recibe los mensajes rápidos como en la app, ve la alarma cuando alguien pide ayuda con un SOS, oye el audio que otra persona comparte con su franja, su volumen propio y su silencio, y comparte el enlace de la frecu desde la cabecera. Es el AC11 de la épica.

## Fuera de alcance

- Enviar SOS, compartir la ubicación y compartir el audio desde el navegador (fuera de la épica). La hoja de mensajes no lleva el botón de SOS ni «Compartir mi ubicación».
- Distancia y rumbo en la alarma de SOS: el invitado web no comparte su ubicación, así que la alarma usa el texto sin distancia.
- La curva de tono y la ecualización del audio compartido de la app (fuera de la épica).
- El aviso «No se pudo enviar»: la hoja solo se abre con la sala unida, y la caída la trata C5.
- Sin micrófono, Wake Lock y vuelta a la pestaña (C4), y caída y traspaso del anfitrión (C5).

## Supuestos

- A1: Quien comparte en la app ofrece su enlace (`share_offer`) a cada participante, incluido el invitado web, y acepta su `share_answer` como el de la app.
  - impacto: alto
- A2: En Safari de iPhone `audio.volume` no se puede cambiar (queda en 1). Allí el volumen propio pasa por Web Audio (`GainNode`) con el `<audio>` silenciado; en los demás navegadores basta `audio.volume`.
  - impacto: alto
- A3: `navigator.vibrate` no existe en Safari: en iPhone el SOS y los mensajes no vibran, solo se ven.
- A4: El navegador decodifica en estéreo el Opus de música si la respuesta lleva `stereo=1` en su `a=fmtp`; si no puede, suena en mono.

## Criterios de aceptación

- AC1: CUANDO toca «Mensajes» en la cabecera de la sala ENTONCES ve la hoja «Mensajes rápidos» del prototipo con «Me quedé atrás», «Parada en la próxima», «Necesito combustible» y «Todo bien» (sin SOS ni ubicación) y «Cerrar». CUANDO elige uno ENTONCES envía `quick_message` con su `peerId` y su `kind`, la hoja se cierra y la isla dice «Enviado · texto» durante 2,6 s.
- AC2: CUANDO llega un `quick_message` de otra persona de la frecu, que no es SOS, ENTONCES la isla muestra su firma con su color de la malla y «Nombre · texto» durante 2,6 s y el teléfono vibra si el navegador lo permite. Un `kind` desconocido, o de alguien que no está en la frecu, se ignora.
- AC3: CUANDO llega un SOS ENTONCES la alarma de la app tapa la sala (siempre oscura): «SOS», «Nombre necesita ayuda», «Avisa al grupo si vas hacia allá. La alarma sigue hasta que la atiendas.», «Voy en camino» y «Entendido»; vibra y vuelve a vibrar cada 5 s mientras quede alguna. Hay una por persona y sale la más antigua primero. «Voy en camino» la cierra y envía `quick_message` con `onMyWay`; «Entendido» solo la cierra. Al terminar la sala se olvidan.
- AC4: CUANDO otra persona comparte audio (`share_audio` con `active: true` y su `share_offer`) ENTONCES el invitado web responde `share_answer` en un enlace aparte del de la voz, solo de recepción y con el Opus de música (`stereo=1`, `sprop-stereo=1`, `maxaveragebitrate=96000`, `maxplaybackrate=48000`, `useinbandfec=1`), envía sus candidatos en `share_ice` (los que llegan antes de la descripción remota se aplican después), y el audio suena en su propio `<audio>`, sin el procesado de la voz, con entrada suave de 1 s. Ve el aviso «Nombre empezó a compartir audio» con su firma, «Comparte audio» bajo su nombre en la malla, «Nombre comparte audio» en la isla cuando nadie habla, y la franja «Audio de Nombre».
- AC5: CUANDO mueve el volumen de la franja o toca «Silenciar» ENTONCES cambia solo el audio compartido en su navegador (las voces siguen igual y nadie más se entera); «Activar» lo devuelve. Mientras alguien habla (otra persona, o él en PTT) el audio compartido baja al 25 % de su volumen. CUANDO llega `share_audio` con `active: false`, sale quien comparte o termina la sala ENTONCES se cierra ese enlace, se quita la franja y deja de sonar.
- AC6: CUANDO toca «Compartir enlace» en la cabecera ENTONCES se abre la hoja para compartir del sistema (`navigator.share`) con la URL completa de la página, incluido el fragmento `#c=…`. Si el navegador no la tiene, o falla por algo que no sea cancelar, copia la URL al portapapeles y muestra «Enlace copiado».
- AC7: CUANDO se abre la sala con `wrangler dev` y un anfitrión simulado, a tamaño de teléfono, en claro y oscuro ENTONCES la cabecera lleva «Mensajes», «Compartir enlace» y «Salir», y la hoja de mensajes, «Enviado», un mensaje recibido, la alarma de SOS, el aviso y la franja del audio compartido (con volumen y silencio) y «Enlace copiado» se ven como en el prototipo, sin errores de CSP en la consola.
  - test: manual

## Diseño

- **Protocolo (`protocol.ts`).** Se leen y escriben `quick_message` (`peerId`, `kind`), `share_audio` (`peerId`, `active`), `share_offer` y `share_answer` (`from`, `to`, `sdp`) y `share_ice` (como `ice`), espejo de `SignalingMessage`. `QUICK_KINDS` lista los tipos de `QuickMessageKind`; un `kind` desconocido se descarta al leer.
- **Sesión (`session.ts`).** Cambio acotado: con la sala unida, esos cinco tipos salen tal cual en un aviso `relay` para los módulos nuevos. Nada más de la sesión cambia.
- **Mensajes (`messages.ts`, sin DOM).** `Messages` envía un preset o `onMyWay`, lleva el aviso de la isla (recibido o enviado, 2,6 s como `RoomIslandEvent.duration`) y la lista de SOS sin atender (uno por persona, el más antiguo primero), vibra (`tick`, `talk` y `sos` como `HapticPattern`) y recuerda cada 5 s, como `SosAlerts` y `RoomMessages` de la app. Recibe el reloj, el envío, la vibración y el nombre de cada persona por parámetro.
- **Audio compartido (`share.ts`, sin DOM).** `SharedAudio` sigue a quien comparte como `ShareAudioRepositoryImpl` en quien oye: `share_audio` activo o inactivo, `share_offer` respondido con un `PeerLike` propio y `tuneOpusMusic`, `share_ice` con su cola de candidatos, `peer_left` y cierre. El volumen aplicado es `sharedAudioVolume` (0 en silencio, ×0,25 mientras alguien habla) por la entrada suave de 1 s (`fadeIn`), y se avisa solo cuando cambia. `tuneOpusMusic` usa la misma fusión que `tuneOpus`: `mesh.ts` la expone con sus parámetros (`tuneOpusWith`) sin cambiar `tuneOpus`.
- **«Compartir enlace» (`invite.ts`, sin DOM).** `shareLink(url, deps)` intenta `share({ url })`; si no existe o falla con algo distinto de `AbortError`, copia con la función que recibe. Devuelve `shared`, `cancelled`, `copied` o `failed`. `invitado.ts` pasa a la llamada su `copyText` (con el respaldo de `execCommand`).
- **Página.** `ui/messages.ts`: la hoja `quick` del prototipo sin SOS ni ubicación, la alarma `.sos-ov` y el contenido de la isla de mensajes. `ui/strip.ts`: la franja `stripTheirs` con un `<input type="range">` con la apariencia de `.sa-track`, el botón de silencio, el aviso `.toast` (con firma o ícono) y `SharedAudioOut`, el `<audio>` del audio compartido (se crea y arranca en el toque de «Entrar»; con `volume` fijo usa un `GainNode`). `ui/room.ts` suma a la cabecera «Mensajes» y «Compartir enlace» (`webRoom()` del prototipo), y a la sala la isla de mensajes y de audio compartido, «Comparte audio» bajo el nombre, la franja entre la malla y los controles, la alarma y el aviso; la hoja de salir y la de mensajes comparten su apertura. `call.ts` crea `Messages` y `SharedAudio` con el `welcome`, les pasa los `relay`, `peer_left` y quién habla, y los suelta al terminar.
- **Textos (`i18n.ts`).** De las claves de slang `messages.*` y `shareAudio.strip.*`, `shareAudio.started`, `shareAudio.island.theirs`, `shareAudio.mesh.theirs` y `room.sheets.invite.internet.share`, en es y en; «Enlace copiado» ya existe.
- **Estilos (`invitado.css`).** `.sa-strip`, `.sa-sub`, el control de volumen y el aviso `.sa-toast` del prototipo de compartir audio; la alarma, la hoja y el aviso fijos a la pantalla, como la hoja de salir.

## Archivos

- modificar cloud/guest/protocol.ts — `quick_message`, `share_audio`, `share_offer`, `share_answer` y `share_ice`, con `QUICK_KINDS`.
- modificar cloud/guest/session.ts — aviso `relay` con esos mensajes una vez unida la sala.
- modificar cloud/guest/mesh.ts — `tuneOpusWith(sdp, params)` para reutilizar la fusión de Opus; `tuneOpus` no cambia.
- modificar cloud/guest/invite.ts — `shareLink`: hoja del sistema o copia del enlace.
- crear cloud/guest/messages.ts — mensajes rápidos, aviso de la isla, SOS sin atender y vibración.
- crear cloud/guest/share.ts — recepción del audio compartido, `tuneOpusMusic`, volumen, atenuación y entrada suave.
- crear cloud/guest/ui/messages.ts — hoja de mensajes rápidos, alarma de SOS y contenido de la isla.
- crear cloud/guest/ui/strip.ts — franja del audio compartido, avisos y `SharedAudioOut`.
- modificar cloud/guest/ui/room.ts — cabecera con «Mensajes» y «Compartir enlace», isla, malla, franja, alarma y aviso.
- modificar cloud/guest/call.ts — arma mensajes, audio compartido y «Compartir enlace» en la llamada.
- modificar cloud/guest/i18n.ts — textos es/en de mensajes, SOS, audio compartido y «Compartir enlace».
- modificar cloud/guest/invitado.css — franja, aviso, alarma y hoja de mensajes en el marco de página.
- modificar cloud/guest/invitado.ts — pasa `copyText` a la llamada.
- crear cloud/test/messages.test.ts — protocolo de mensajes, `Messages` y `shareLink` con un reloj falso (AC1, AC2, AC3, AC6).
- crear cloud/test/share.test.ts — protocolo y `SharedAudio` con un `RTCPeerConnection` y un reloj falsos (AC4, AC5).

## Tareas

- [x] T1: Protocolo de mensajes y audio compartido, y aviso `relay` de la sesión
  - files: cloud/guest/protocol.ts, cloud/guest/session.ts, cloud/test/messages.test.ts
  - ac: AC1, AC2, AC4
  - verify: cd cloud && npm run typecheck && npm test
- [x] T2: Mensajes rápidos, SOS sin atender y «Compartir enlace» sin DOM
  - files: cloud/guest/messages.ts, cloud/guest/invite.ts, cloud/test/messages.test.ts
  - ac: AC1, AC2, AC3, AC6
  - verify: cd cloud && npm run typecheck && npm test
- [x] T3: Recepción del audio compartido, Opus de música y volumen propio sin DOM
  - files: cloud/guest/share.ts, cloud/guest/mesh.ts, cloud/test/share.test.ts
  - ac: AC4, AC5
  - verify: cd cloud && npm run typecheck && npm test
- [x] T4: Cabecera, hoja de mensajes, isla, alarma, franja y avisos en la sala del navegador
  - files: cloud/guest/ui/messages.ts, cloud/guest/ui/strip.ts, cloud/guest/ui/room.ts, cloud/guest/call.ts, cloud/guest/i18n.ts, cloud/guest/invitado.css, cloud/guest/invitado.ts
  - ac: AC1, AC2, AC3, AC4, AC5, AC6, AC7
  - verify: cd cloud && npm run typecheck && npm test

## Riesgos

- R1: Safari puede no reproducir el audio compartido sin un gesto, o no pasar una pista WebRTC remota a Web Audio — mitigación: su `<audio>` se crea y arranca en el toque de «Entrar», un toque en la sala lo reintenta y se prueba en iPhone en C7.
- R2: Chrome no lleva a Web Audio una pista remota que no esté en un elemento multimedia — mitigación: en Chrome se usa `audio.volume`, sin Web Audio; el `GainNode` es solo para el navegador que no deja cambiar el volumen.
- R3: C4 y C5 tocan `session.ts`, `call.ts` y `ui/room.ts` en paralelo — mitigación: cambios acotados en esos archivos y la lógica nueva en módulos propios.

## Cierre

### Resumen

- `protocol.ts` lee y escribe `quick_message`, `share_audio`, `share_offer`, `share_answer` y `share_ice` (`QUICK_KINDS`, `decodeRelay`); `session.ts` los pasa en un aviso `relay` solo con la sala unida.
- `messages.ts` (sin DOM): envío de los cuatro mensajes y de «Voy en camino», aviso de la isla de 2,6 s, SOS sin atender (uno por persona, el más antiguo primero, vibra cada 5 s) y vibración como `HapticPattern`. `invite.ts` suma `shareLink` (hoja del sistema; sin ella o si falla, copia; si se cancela, nada).
- `share.ts` (sin DOM): `SharedAudio` responde `share_offer` en un enlace aparte de solo recepción con `tuneOpusMusic`, con cola de candidatos `share_ice`, volumen propio, silencio, atenuación al 25 % mientras alguien habla y entrada suave de 1 s; se cierra con `share_audio` inactivo, `peer_left` o el fin. `mesh.ts` expone `tuneOpusWith` sin cambiar `tuneOpus`.
- Página: cabecera con «Mensajes», «Compartir enlace» y «Salir»; hojas de salir y de mensajes en `ui/sheets.ts`; isla de mensajes y de audio compartido, alarma de SOS opaca y siempre oscura (`ui/messages.ts`); franja con volumen y silencio, «Comparte audio» bajo el nombre, avisos y `SharedAudioOut` (`ui/strip.ts`); el botón de hablar se compacta con la franja.
- 27 pruebas nuevas en `messages.test.ts` y `share.test.ts` (131 en `cloud/`).
- Revisado con `wrangler dev` y un anfitrión simulado a 375 × 812, claro y oscuro: hoja de mensajes y «Enviado» (el anfitrión recibe `quick_message`), mensaje recibido en la isla, dos SOS en orden con «Voy en camino» (`onMyWay`) y «Entendido», audio compartido real desde otra pestaña (respuesta `a=recvonly` con `stereo=1`, `sprop-stereo=1` y 96 kbps; conexión establecida; volumen 0,4, silencio, atenuación a 0,1 con alguien hablando; fin con `share_audio` inactivo), aviso «Ana empezó a compartir audio», hoja del sistema con la URL completa y «Enlace copiado». Sin errores de CSP (solo el 503 de TURN sin credenciales en local).

### Desviaciones

- `decode` no cambió: una prueba aprobada de C3 exige que descarte `quick_message`, así que los mensajes nuevos se leen con `decodeRelay` aparte.
- `cloud/guest/ui/sheets.ts` se sumó en T4 (S1): `ui/room.ts` pasaba de 500 líneas; las hojas de salir y de mensajes viven aparte, y la franja y la alarma, en `ShareStrip` y `SosLayer`.
- La alarma de SOS usa fondo opaco (`--bg-0`) como `SosAlertView` de la app, no el `.94` del prototipo.
- Se sumó el texto «No se pudo copiar el enlace» para cuando no hay hoja del sistema ni portapapeles.

### Decisiones

- El volumen propio usa `audio.volume`; solo donde no se puede cambiar (Safari en iPhone) pasa por un `GainNode` con el `<audio>` silenciado, porque Chrome no lleva a Web Audio una pista remota sin elemento.
- Arrastrar el volumen estando en silencio lo activa, como `setVolume` de la app.
- Los avisos de HTML sin escapar se revisaron: los nombres pasan por `esc()` en `sosOverlay`, `stripView`, `islandEvent`, `shareIsland` y el aviso de inicio; los demás textos son constantes de `i18n.ts`.

### Pendientes

- P276: probar en teléfonos reales (C7) el audio compartido y su volumen en iPhone (Web Audio), el estéreo en Android y la vibración del SOS y los mensajes.
