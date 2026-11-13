---
kind: standard
epic: 20261111-invitado-web
slice: C5
---

# Caída y traspaso del anfitrión por internet en el invitado web

## Objetivo

Cuando el anfitrión de una frecu por internet pasa la frecu (`host_handover`) o se cae (`host_lost`), el invitado web ya no ve «Esta frecu no está al aire»: vuelve al mismo socket de invitado con su id y el turno conocido siguiendo el plan de caída de la app, sigue en la frecu con el nuevo anfitrión y la voz con los demás no se corta. Para eso el anfitrión nuevo (en la app) le guarda su lugar con su mismo id, aunque esté fuera de la sucesión (P241).

## Fuera de alcance

- Que el invitado web tome la frecu: en su turno de la sucesión solo pasa a la siguiente persona.
- La reconexión al volver a la pestaña, sin micrófono y Wake Lock (C4); mensajes, SOS, audio compartido y «Compartir enlace» (C6).
- Reconectar con backoff una frecu sin `room_state` o sin traspaso: el invitado web sigue viendo «fuera del aire», como hoy.
- Un aviso emergente «X lleva ahora la frecu» en la página: la cabecera nombra al nuevo anfitrión.
- Quitar `hostSecret` del `room_state` que reciben los invitados web.
- Probarlo en teléfonos reales (C7) y desplegar el Worker.

## Supuestos

- A1: Toda frecu por internet tiene traspaso (`room_state.state.handover` es `true` con `reach: internet`), así que el invitado web siempre recibe la sucesión tras su `welcome`.
- A2: La app guarda los participantes (con `web`) mientras reconecta o sigue un traspaso, así que quien toma la frecu sabe quiénes son los invitados web.
  - impacto: alto
- A3: El Worker responde `404` (o cierra) al socket de invitado mientras nadie toma la frecu, de modo que cada intento fallido es rápido y el plan avanza.
- A4: Mientras la señalización cambia de anfitrión, los `RTCPeerConnection` ya conectados siguen pasando audio sin el socket.

## Criterios de aceptación

- AC1: CUANDO el invitado web está en una frecu con sucesión (`room_state` con `handover`) y llega `{"t":"host_lost"}`, se cierra su socket o pasan 15 s sin mensajes ENTONCES no termina: queda reconectando y sigue el plan de caída de la app (dos reintentos con esperas de 1 y 2 s y, por cada persona de la sucesión sin el anfitrión caído ni él mismo, dos pasos de 1 y 2 s), en cada paso abre el mismo socket de invitado y envía `join` con su `peerId` y el `term` conocido. Si ningún paso recibe `welcome` (cierre, `404`, `rejected` o 5 s sin abrir, 3 s sin `welcome`), ve «Esta frecu no está al aire».
- AC2: CUANDO llega `host_handover` ENTONCES, al caer el socket del anfitrión que sale, vuelve al mismo socket con su id y su turno con esperas de 1, 2, 4, 8 y 15 s, y si ninguna funciona ve «Esta frecu no está al aire».
- AC3: CUANDO vuelve con su mismo id ENTONCES sigue en la frecu sin rehacer los enlaces que siguen conectados: solo cierra el del anfitrión que se fue (y de quien ya no está), vuelve a ofrecer a quien tenía el enlace caído o no lo tenía, y reenvía su `talk_state`. Si recibe otro id, rehace la malla como quien llega. La cabecera dice «Anfitrión · <nuevo>».
- AC4: CUANDO está reconectando ENTONCES la isla y la cabecera dicen «Reconectando» y la malla no se cierra.
- AC5: CUANDO un teléfono toma la frecu (traspaso o caída) y había invitados web ENTONCES les guarda su lugar con su mismo id, fuera de la sucesión (no están en los `members` de `room_state`): su `join` con ese `peerId` recibe el `welcome` con su mismo id y `web: true`, y quien llega después recibe un id mayor que todos los heredados, también los de los invitados web.
- AC6: CUANDO el invitado web lee `room_state` y `host_handover` ENTONCES toma el turno, si hay traspaso y el orden de la sucesión; y su `join` de vuelta lleva `peerId` y `term`, como el de la app.

## Diseño

- **Invitado web (TypeScript).**
  - `protocol.ts`: lee `room_state` (turno, `handover` y los ids de `members`) y `host_handover` (`to`, `term`); `joinMessage` acepta `peerId` y `term` opcionales.
  - `handover.ts` (nuevo, sin DOM): `failoverWaits` (el plan de caída de `FailoverPlan` sin el paso de tomarla), `FOLLOW_WAITS` (el backoff de la app al seguir un traspaso) y `relink` (qué enlaces cerrar y a quién volver a ofrecer al volver con su mismo id).
  - `session.ts`: guarda la última sucesión; al caer, si hay sucesión con traspaso, en lugar de terminar recorre las esperas: cada intento abre un socket nuevo (los avisos de los sockets viejos se ignoran), envía `join` con `peerId` y `term` y espera el `welcome`. Mientras tanto la fase sigue `joined` con `reconnecting: true`. Al volver emite `rejoined` con `sameId`, `others` y `gone`.
  - `call.ts`: con `rejoined` aplica `relink` a la malla (o la rehace si cambió el id) y reenvía `talk_state`.
  - `ui/room.ts`: `RoomModel.reconnecting` pone «Reconectando» en la isla y la cabecera.
- **App (Dart).** `InheritedRoom` lleva `webGuests` (los participantes con `web` que tenía quien la toma, menos él y el anfitrión anterior). El servidor les guarda el lugar como a los heredados (mismo id, `web` y `remote`, hasta que se les acaba el latido) sin sumarlos a la sucesión, y `lastPeerNumber` también los cuenta. `HostTakeover.openServer` recibe `webGuests` y `_takeOver` se los pasa desde sus participantes.
- **Pruebas.** Vitest en `cloud/test/failover.test.ts` (sesión con socket y reloj falsos, `failoverWaits`, `relink`, lectura de mensajes). Dart en `test/features/room/data/web_seat_test.dart` (servidor abierto con `HostTakeover.openServer` y conexiones falsas).

## Archivos

- modificar cloud/guest/protocol.ts — leer `room_state` y `host_handover`; `join` con `peerId` y `term`
- crear cloud/guest/handover.ts — plan de caída, esperas al seguir un traspaso y `relink`
- modificar cloud/guest/session.ts — sucesión conocida, reintentos con su id y evento `rejoined`
- modificar cloud/guest/call.ts — rehacer solo los enlaces caídos al volver y reenviar `talk_state`
- modificar cloud/guest/ui/room.ts — «Reconectando» en la isla y la cabecera
- crear cloud/test/failover.test.ts — pruebas de AC1 a AC4 y AC6
- modificar lib/features/room/data/datasources/room_succession.dart — `InheritedRoom.webGuests` y `lastPeerNumber`
- modificar lib/features/room/data/datasources/signaling_server_datasource.dart — guardar el lugar de los invitados web heredados
- modificar lib/features/room/data/repositories/room_reconnection.dart — `openServer` con `webGuests`
- modificar lib/features/room/data/repositories/room_repository_takeover.dart — pasar los invitados web al tomar la frecu
- crear test/features/room/data/web_seat_test.dart — prueba de AC5
- modificar docs/protocolo.md — el invitado web sigue el plan de caída sin tomarla y el anfitrión nuevo le guarda su lugar

## Tareas

- [x] T1: Lugar del invitado web con el anfitrión nuevo (app)
  - files: lib/features/room/data/datasources/room_succession.dart, lib/features/room/data/datasources/signaling_server_datasource.dart, lib/features/room/data/repositories/room_reconnection.dart, lib/features/room/data/repositories/room_repository_takeover.dart, test/features/room/data/web_seat_test.dart
  - ac: AC5
  - verify: flutter test test/features/room/data/web_seat_test.dart
- [x] T2: Mensajes y plan de caída del invitado web
  - files: cloud/guest/protocol.ts, cloud/guest/handover.ts, cloud/guest/session.ts, cloud/test/failover.test.ts
  - ac: AC1, AC2, AC6
  - verify: cd cloud && npm test && npm run typecheck
- [x] T3: Malla y sala al volver con el nuevo anfitrión
  - files: cloud/guest/call.ts, cloud/guest/ui/room.ts, cloud/guest/handover.ts, cloud/test/failover.test.ts
  - ac: AC3, AC4
  - verify: cd cloud && npm test && npm run typecheck
- [x] T4: Protocolo
  - files: docs/protocolo.md
  - ac: AC5
  - verify: flutter analyze

## Riesgos

- R1: C4 también reconecta desde `session.ts` y `call.ts` — la lógica nueva vive en `handover.ts` y el evento `rejoined`, que C4 puede reutilizar; los conflictos se resuelven conservando los dos.
- R2: Si el plan del invitado web va más lento que el de la app (intentos de 5 s), llega tarde a su lugar y el latido de 15 s lo libera — recibe otro id y rehace la malla (AC3), como en la app.

## Cierre

### Resumen

El invitado web ya no queda fuera del aire cuando el anfitrión por internet se cae o pasa la frecu: guarda el último `room_state` y vuelve al mismo socket de invitado con su id y su turno, siguiendo el plan de caída de la app (sin tomarla) o, tras `host_handover`, las esperas de la reconexión. Mientras tanto la malla sigue y la sala dice «Reconectando»; al volver con su id solo cierra el enlace de quien se fue y rehace los caídos. En la app, quien toma la frecu guarda el lugar a los invitados web con su mismo id, fuera de la sucesión, y sus ids nuevos siguen después de los suyos (P241 y P240).

### Desviaciones

- `failover.test.ts` reúne las pruebas de AC1 a AC3 y AC6; la UI de AC4 («Reconectando» en la isla y la cabecera) no tiene prueba automática: se comprueba el estado `reconnecting` de la sesión.
- El paso de la isla y la cabecera reutiliza el texto `reconnecting` que ya existía, sin claves nuevas en `i18n.ts`.

### Decisiones

- La lógica sin DOM vive en `guest/handover.ts` (`failoverWaits`, `FOLLOW_WAITS`, `relink`) y la sesión emite `rejoined`, para que C4 la reutilice al volver a la pestaña.
- Sin `room_state` con traspaso, caerse sigue siendo fuera del aire (como fijan las pruebas de C3).
- Un `rejected` durante la vuelta (por ejemplo `stale_term`) cuenta como paso fallido y el plan sigue.
- Mientras reconecta, la sesión no envía la señal de la malla ni `talk_state`; el micrófono no se toca.

### Pendientes

- P270: el `room_state` que recibe el invitado web lleva `hostSecret`.
- P271: probar en teléfonos reales la caída y el traspaso con un invitado web (C7).
