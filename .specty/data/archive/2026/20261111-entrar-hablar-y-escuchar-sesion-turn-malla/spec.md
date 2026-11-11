---
kind: standard
epic: 20261111-invitado-web
slice: C3
---

# Entrar, hablar y escuchar: sesión, TURN, malla WebRTC, sala, PTT con barra espaciadora, modo abierto, rechazos, fuera del aire, salir y fin de la transmisión

## Objetivo

«Entrar a la frecu» deja de ser un punto de enganche vacío: el invitado web pide el micrófono, se une por el socket de invitado con `client: "web"`, pide TURN, entra en la malla WebRTC y ve la sala del prototipo (`webRoom()` de `docs/diseno/prototipo/invitado-web.js`). Habla con PTT (botón o barra espaciadora) o en micrófono abierto, oye a todos, y ve los avisos de código incorrecto, frecu llena, versión, «Esta frecu no está al aire», la hoja de salir y «Fin de la transmisión».

## Fuera de alcance

- Sin micrófono como pantalla propia («Solo escuchas», «Sin micrófono» y volver a pedir el permiso), Wake Lock, el aviso de la primera vez y la vuelta a la pestaña con reconexión con el mismo id (C4). Aquí, si se niega el permiso, la malla igual escucha (transceptor de solo recepción) y el botón de hablar queda apagado.
- `host_lost`, `host_handover`, `host_changed` y `room_state` (C5): en este corte una caída tras el `welcome` lleva a «Esta frecu no está al aire» con «Intentar de nuevo».
- Mensajes rápidos, SOS, audio compartido y «Compartir enlace» (C6): la cabecera de la sala solo lleva «Salir»; C6 suma «Mensajes» y «Compartir enlace».
- Detección de voz en micrófono abierto y niveles de audio reales en la malla: el invitado web envía `isSpeaking: false` en abierto, y las animaciones usan la voz sintética del motor (`voice()`).
- Pruebas en teléfonos reales (C7), desplegar el Worker y cambios en la app (`lib/`).

## Supuestos

- A1: El navegador no deja leer el estado HTTP de un WebSocket rechazado: el `404` (sin anfitrión), el `503` (sala llena en el Durable Object) y un socket que no abre en 5 s se ven igual, y los tres llevan a «Esta frecu no está al aire».
- A2: La app acepta las ofertas del navegador sin cambios: `sendrecv` con micrófono y `recvonly` sin él, Opus ajustado con los mismos parámetros que `tuneOpus` de `opus_sdp.dart`.
  - impacto: alto
- A3: Con `getUserMedia` concedido, Safari y Chrome reproducen el audio remoto en `<audio playsinline autoplay>` sin otro gesto; además, los `<audio>` se crean y arrancan en el toque de «Entrar», y un toque en la sala reintenta los que no suenen.
- A4: Los fixtures de `cloud/test/fixtures/protocolo/` se importan como módulos JSON (Vite), con `resolveJsonModule` en `cloud/tsconfig.json`.
- A5: Los lienzos `mesh` y `ptt` del motor leen su estado por referencia (`st()`): la sala cambia esos objetos en su sitio y redibuja solo la isla, las leyendas, la cabecera y el botón, sin rehacer la vista.
- A6: «Descargar Frecu» abre `https://frecu.app/` (la landing) mientras no haya enlaces a las tiendas.
- A7: Una `offer` sobre un enlace ya negociado cierra el viejo y responde con uno nuevo, como la app.

## Criterios de aceptación

- AC1: CUANDO toca «Entrar a la frecu» con un nombre ENTONCES se pide el micrófono (`echoCancellation`, `noiseSuppression` y `autoGainControl`), ve «Conectando» (isla «Conectando…», su nodo «Conectando», botón «En espera» apagado), se abre `wss://<host>/rooms/<id>/guest`, se envía `join` con `displayName`, `accessCode`, `protocolVersion: 1` y `client: "web"`, y se pide `POST /rooms/<id>/turn` (si no responde bien en 5 s, queda `stun:stun.cloudflare.com:3478`). CUANDO llega `welcome` ENTONCES ve la sala del prototipo: isla «En línea · N/6», el nombre de la frecu (`roomName` del `welcome` o del enlace), «Anfitrión · nombre», la malla con cada persona en su lugar y su color como en la app («Tú» abajo, «Navegador» o «Por internet» bajo los demás), la nota y «Por internet», sin selector de salida y con el botón de hablar algo menor. Todo nombre que llega por la red se escapa.
- AC2: CUANDO llega `welcome` ENTONCES el invitado web envía una `offer` a cada persona que ya estaba (con Opus a 48 kbps: `maxaveragebitrate=48000`, `maxplaybackrate=48000`, `useinbandfec=1`, `stereo=0`), aplica sus `answer`, responde `answer` a las `offer` de quien llega después, intercambia `ice` (los candidatos que llegan antes de la descripción remota se aplican después) y el audio de cada persona suena en su propio `<audio>`. Con `peer_joined` la persona aparece en la malla y con `peer_left` sale y se cierra su enlace. Un enlace que no conecta en 15 s queda «Sin audio». Envía `ping` cada 5 s, y 15 s sin ningún mensaje del anfitrión cuentan como caída.
- AC3: CUANDO mantiene el botón de hablar, o la barra espaciadora fuera de un campo de texto, en PTT ENTONCES la pista transmite (`track.enabled`) solo mientras lo mantiene, envía `talk_state` con `isSpeaking: true` al empezar y `false` al soltar, y la isla dice «Al aire · mm:ss», el botón «Al aire» y su nodo «Al aire». CUANDO otra persona envía `talk_state` hablando ENTONCES la isla dice «Ana · hablando», su nodo «Hablando» y la pista «Ana está hablando · puedes responder»; con `muted: true`, su nodo dice «Silenciado». CUANDO elige «Abierto» ENTONCES transmite siempre (`talk_state` con `isSpeaking: false` sin `muted`, isla «Micrófono abierto · N/6», botón «Abierto»), tocar el botón lo silencia (`muted: true`, «Silencio», isla «Silenciado · N/6») y tocarlo otra vez lo abre; volver a PTT deja de transmitir. Al entrar alguien reenvía su `talk_state`.
- AC4: CUANDO no puede entrar ENTONCES vuelve a la invitación con el aviso del prototipo y suelta el micrófono y los enlaces: `rejected(invalidAccessCode)` → «El código del enlace no coincide. Pídele al anfitrión que te lo comparta otra vez.» con «Abrir en la app Frecu» (`frecu://join?…`); `rejected(roomFull)` → «La frecu está llena. Ya hay 6 personas. Cuando alguien salga podrás entrar.» con «Intentar de nuevo»; `rejected(versionMismatch)` → «Esta página quedó desactualizada. Recárgala para entrar.» con «Recargar la página». CUANDO el socket no abre (A1), o se cae después del `welcome` sin `room_closed` ENTONCES ve «Esta frecu no está al aire» con la nota de la frecu y «Intentar de nuevo», que vuelve a entrar con el mismo nombre.
- AC5: CUANDO toca «Salir» ENTONCES ve la hoja «¿Salir de la frecu?» con «Podrás volver a unirte con el código de acceso.», «Salir de la frecu» y «Cancelar»; al confirmar envía `leave`, cierra el socket, los enlaces y el micrófono, y vuelve a la invitación con su nombre. CUANDO llega `room_closed` ENTONCES ve «Fin de la transmisión» con «El anfitrión cerró la frecu. Con la app también puedes abrir las tuyas y hablar con la pantalla apagada.», la duración desde el `welcome` (`mm:ss`, o `h:mm:ss`), las personas (el máximo que hubo a la vez, con dos cifras), la nota, «Descargar Frecu» y «Cerrar», que vuelve a la invitación.
- AC6: CUANDO las pruebas de vitest leen los mensajes de contrato de `cloud/test/fixtures/protocolo/` ENTONCES el `join` que arma el invitado web es igual a `join_web.json`, `welcome_web.json` y `peer_joined_web.json` se leen con `web: true` en el participante web, y `join_app.json` se lee sin `client`.
- AC7: CUANDO se abre la página con `wrangler dev` en el navegador, en tamaño de teléfono, claro y oscuro, sin anfitrión ENTONCES «Entrar a la frecu» pide el micrófono, muestra «Conectando» y termina en «Esta frecu no está al aire», con «Intentar de nuevo», sin errores de CSP en la consola.
  - test: manual

## Diseño

- **Sin DOM en la lógica.** `protocol.ts`, `session.ts`, `mesh.ts` y `talk.ts` no usan tipos del navegador: reciben por parámetro el socket (`SocketLike`: `send`, `close`, `onopen`, `onmessage`, `onclose`, `onerror`), la fábrica de `RTCPeerConnection` (`PeerLike`) y el reloj (`Clock`), así que se prueban en vitest con un WebSocket, un `RTCPeerConnection` y un reloj falsos, y compilan con el `tsconfig` del Worker. El DOM vive en `invitado.ts` y `ui/`.
- **`protocol.ts`.** Tipos de los mensajes que usa el invitado (espejo de `SignalingMessage`: `join`, `welcome`, `rejected`, `peer_joined`, `peer_left`, `offer`, `answer`, `ice`, `talk_state`, `ping`, `pong`, `room_closed`, `leave`, y el sobre `{"t":"host_lost"}`), `PROTOCOL_VERSION = 1`, `joinMessage(name, code)` y `decode(text)`, que valida los campos que usa y devuelve `null` con un mensaje inválido o de un tipo que el invitado no conoce.
- **`session.ts`.** `GuestSession` abre el socket (`/rooms/<id>/guest`, mismo host, `wss` o `ws` según la página), espera 5 s a que abra, envía `join` al abrir y sigue las fases `connecting → joined`, o termina en `rejected(reason)`, `offAir`, `closed` (con `room_closed`, la duración y el máximo de personas) o `left`. Guarda `peerId`, el nombre y la nota de la frecu y la lista de participantes (con `isSpeaking` y `isMuted` de cada `talk_state`). Latido: `ping` cada 5 s y caída a los 15 s sin mensajes. Avisa a sus suscriptores en cada cambio y pasa `offer`, `answer`, `ice` y la lista a la malla. `leave()` envía `leave` y cierra.
- **`mesh.ts`.** `Mesh` lleva un `PeerLike` por persona con los `iceServers` de TURN: `connectTo(id)` (oferta), `handle(msg)` (`offer`, `answer`, `ice`), `close(id)` y `closeAll()`. Sin pista local agrega un transceptor `recvonly`. Cada persona tiene su cola, de modo que los mensajes se procesan en orden, y los candidatos tempranos esperan a la descripción remota. `tuneOpus(sdp)` es la misma fusión pura e idempotente que la app. Avisa del estado ICE de cada enlace (conectando, conectado, reconectando, desconectado; 15 s sin conectar = desconectado) y de cada pista remota. `fetchIceServers(fetch, url)` pide TURN con 5 s de espera.
- **`talk.ts`.** `Talk` lleva el modo (`ptt` o `open`), si se mantiene el botón y si está silenciado; fija `track.enabled` y envía `talk_state` solo cuando cambia; `announce()` lo reenvía con `peer_joined`.
- **`ui/room.ts`.** La sala de `webRoom()` en plantillas de texto: isla, cabecera (nombre, «Anfitrión · nombre», «Salir»), malla (lienzo `mesh` del motor con los lugares y colores de `assignMeshSlots` y `meshNodeColor` de la app: la persona propia en el 0 y quien llega en el primer libre de `[3, 1, 5, 2, 4]`), leyendas, nota, «Por internet», selector PTT/Abierto y botón de hablar (lienzo `ptt`). Los punteros y la barra espaciadora mantienen el botón; soltar, cancelar, perder el foco o esconder la pestaña lo sueltan. La hoja de salir es la del prototipo (`SH.leave`).
- **`ui/closed.ts`.** «Esta frecu no está al aire» y «Fin de la transmisión» (`offAir()` del prototipo, lienzo `flat`), con `formatDuration` como `formatClosureDuration` de la app.
- **`invitado.ts`.** `enterRoom`: pide el micrófono, crea los `<audio>` en el gesto, pinta «Conectando», arranca TURN y la sesión en paralelo, crea la malla cuando hay `welcome` y TURN, conecta la sala y, al terminar, suelta todo y muestra la invitación con su aviso, «fuera del aire» o el fin. Los avisos de rechazo se suman a las pantallas de la invitación.
- **`i18n.ts`.** Los textos nuevos en es y en, de las claves de slang de la sala (`room.talk.*`, `room.mesh.*`, `room.header.*`, `room.sheets.leave.*`, `room.closure.*`) y del prototipo para lo que la app no tiene. Se quita la clave `brand`, que no se usaba (P245).
- **TURN fuera de `index.ts` (P244).** `TURN_API`, `CLOUDFLARE_STUN` y `turnCredentials` pasan a `src/turn.ts`: el módulo principal del Worker solo exporta `Room` y el manejador, y `wrangler dev` arranca.

## Archivos

- crear cloud/src/turn.ts — `TURN_API`, `CLOUDFLARE_STUN` y las credenciales de TURN, fuera del módulo principal (P244).
- modificar cloud/src/index.ts — importa TURN de `turn.ts` y deja de exportar las constantes.
- modificar cloud/test/worker.test.ts — importa las constantes de `src/turn.ts`.
- modificar cloud/tsconfig.json — `resolveJsonModule` para leer los mensajes de contrato.
- crear cloud/guest/protocol.ts — tipos, `joinMessage` y `decode` de los mensajes del invitado.
- crear cloud/guest/session.ts — sesión de invitado: socket, `join`, fases, latido, participantes, `leave`.
- crear cloud/guest/mesh.ts — malla WebRTC, `tuneOpus` y `fetchIceServers`.
- crear cloud/guest/talk.ts — PTT, micrófono abierto, silencio y `talk_state`.
- crear cloud/test/session.test.ts — contrato, protocolo, sesión y habla con un socket y un reloj falsos (AC1–AC6).
- crear cloud/test/mesh.test.ts — malla, `tuneOpus` y TURN con un `RTCPeerConnection` falso (AC1, AC2).
- crear cloud/guest/ui/room.ts — la sala del navegador, el botón de hablar, la barra espaciadora y la hoja de salir.
- crear cloud/guest/ui/closed.ts — «Esta frecu no está al aire» y «Fin de la transmisión».
- modificar cloud/guest/invitado.ts — `enterRoom`, avisos de rechazo y vuelta a la invitación.
- modificar cloud/guest/i18n.ts — textos es/en de la sala, los avisos y el fin; sin `brand`.
- modificar cloud/guest/invitado.css — sala del navegador (`.wr`), hoja y pantallas de cierre en el marco de página.

## Tareas

- [x] T1: TURN fuera del módulo principal del Worker (P244)
  - files: cloud/src/turn.ts, cloud/src/index.ts, cloud/test/worker.test.ts
  - ac: AC1
  - verify: cd cloud && npm run typecheck && npm test
- [x] T2: Protocolo del invitado y mensajes de contrato (P242)
  - files: cloud/guest/protocol.ts, cloud/tsconfig.json, cloud/test/session.test.ts
  - ac: AC6
  - verify: cd cloud && npm run typecheck && npm test
- [x] T3: Sesión de invitado: join, fases, rechazos, fuera del aire, latido, salir y fin
  - files: cloud/guest/session.ts, cloud/test/session.test.ts
  - ac: AC1, AC2, AC4, AC5
  - verify: cd cloud && npm run typecheck && npm test
- [x] T4: Malla WebRTC, Opus y TURN
  - files: cloud/guest/mesh.ts, cloud/test/mesh.test.ts
  - ac: AC1, AC2
  - verify: cd cloud && npm run typecheck && npm test
- [x] T5: PTT, micrófono abierto y talk_state
  - files: cloud/guest/talk.ts, cloud/test/session.test.ts
  - ac: AC3
  - verify: cd cloud && npm run typecheck && npm test
- [x] T6: Sala, avisos, fuera del aire y fin en la página
  - files: cloud/guest/ui/room.ts, cloud/guest/ui/closed.ts, cloud/guest/invitado.ts, cloud/guest/i18n.ts, cloud/guest/invitado.css
  - ac: AC1, AC3, AC4, AC5, AC7
  - verify: cd cloud && npm run typecheck && npm test

## Riesgos

- R1: Sin anfitrión real no se puede probar aquí la voz de punta a punta — mitigación: la sesión y la malla se prueban con dobles; la página se revisa hasta «Conectando» y «fuera del aire»; la voz real queda para C7.
- R2: El motor del prototipo dibuja con estado mutable compartido y podría no reflejar un cambio — mitigación: la sala muta los mismos objetos que pasó a `st()` y las pruebas manuales cubren cada estado de la isla y el botón.
- R3: La barra espaciadora puede repetir `keydown` o quedarse presionada si la pestaña pierde el foco — mitigación: se ignora `repeat`, y `blur` y `visibilitychange` sueltan el botón.

## Cierre

### Resumen

- `cloud/guest/protocol.ts`, `session.ts`, `mesh.ts` y `talk.ts`, sin DOM: mensajes del invitado (`joinMessage`, `decode` con un lector por tipo), sesión con `join` web, fases, rechazos, fuera del aire, latido de 5/15 s, `leave` y `room_closed`; malla con un enlace por persona, cola por persona, ICE tempranos, `recvonly` sin micrófono, `tuneOpus` como la app y TURN con 5 s y STUN de respaldo; PTT y «Abierto» con `track.enabled` y `talk_state`.
- `cloud/guest/call.ts` arma la llamada (micrófono, sesión, TURN, malla, hablar, un `<audio>` por persona); `ui/room.ts` dibuja la sala de `webRoom()` con el motor (isla, malla con los lugares y colores de la app, nota, «Por internet», PTT/Abierto, botón, barra espaciadora, hoja de salir) y `ui/closed.ts`, «Esta frecu no está al aire» y «Fin de la transmisión». `invitado.ts` suma los avisos de código incorrecto, frecu llena y versión.
- Las pruebas de vitest leen los mensajes de contrato (P242) y prueban la sesión, la malla, TURN y hablar con un socket, un `RTCPeerConnection` y un reloj falsos (99 pruebas en `cloud/`).
- `TURN_API`, `CLOUDFLARE_STUN` y las credenciales pasan a `src/turn.ts`: `wrangler dev` arranca (P244).
- Revisada en el navegador con `wrangler dev` y un anfitrión simulado (375 × 812, claro y oscuro): «Conectando», sala con 4 personas, «Al aire» con la barra espaciadora, «Ana · hablando», «Abierto» y «Silencio», hoja de salir (envía `leave` y vuelve a la invitación), «Fin de la transmisión», los tres rechazos y «Esta frecu no está al aire»; ofertas e ICE salen hacia cada persona; sin errores de CSP.

### Desviaciones

- `cloud/guest/call.ts` se sumó en T6 (S1): `invitado.ts` pasaba de 500 líneas; la llamada, el audio y el socket del navegador viven aparte.
- En el panel del navegador `getUserMedia` no responde: la revisión a mano usó un micrófono sintético (`AudioContext`) y, para los rechazos, uno negado. La voz real queda para C7.

### Decisiones

- Los módulos de lógica reciben socket, fábrica de `RTCPeerConnection` y reloj por parámetro; en el navegador, `RTCPeerConnection` se pasa a `PeerLike` con un `as unknown`, porque sus manejadores tipados con `this` no encajan con una interfaz mínima.
- Un rechazo desconocido (`stale_term`) y una caída tras el `welcome` llevan a «fuera del aire» hasta C5.
- Sin micrófono el invitado entra a escuchar con el botón apagado («Sin micrófono»); su pantalla propia es de C4.
- La cabecera solo lleva «Salir»: «Mensajes» y «Compartir enlace» llegan con C6.
- Los avisos de HTML sin escapar se revisaron: los nombres que llegan por la red pasan por `esc()` o `textContent`; la nota es un entero validado.

### Pendientes

- P258: en micrófono abierto el invitado web no detecta la voz y las animaciones usan la voz sintética del motor.
- P259: «Descargar Frecu» abre `https://frecu.app/` hasta que haya enlaces a las tiendas.
- Oír la voz de punta a punta entre el navegador y la app (C7).
