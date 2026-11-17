---
kind: standard
epic: 20261117-eficiencia-seguridad-del-worker-y-diagnostico
slice: C5
---

# Plazas solo tras el `join` y latido de invitados con auto-respuesta

## Objetivo

Que un socket de invitado del Worker no ocupe plaza ni moleste al anfitrión hasta que envía su `join`, y que el latido corto de los invitados por internet (app y web) lo conteste el propio Durable Object sin despertarlo ni llegar al anfitrión, para que la sala pueda hibernar y nadie llene una frecu con sockets vacíos.

## Fuera de alcance

- El latido del anfitrión (ya usa ping de protocolo WebSocket) y el de la red local (sigue `ping`/`pong` cada 5 s).
- Cambiar el plazo de 60 s del anfitrión instalado (`guestHeartbeatTimeout`) o el de 15 s del invitado.
- Desplegar el Worker: solo código y pruebas.
- Renovar credenciales TURN o tocar `/turn` más allá de que los sockets pendientes no cuentan como miembros.

## Supuestos

- A1: El primer mensaje de todo invitado (app y web, también al volver con `peerId`) es un `join` con `"type":"join"`; el Durable Object solo mira ese `type` (A6 de la épica).
  - impacto: alto
- A2: El latido corto es la cadena exacta `{"type":"beat"}` y su respuesta `{"type":"beat_ack"}` (`setWebSocketAutoResponse`); `jsonEncode` de Dart y la cadena fija del invitado web la producen idéntica.
  - impacto: alto
- A3: Una app nueva puede encontrarse con un Worker (o punto de encuentro de pruebas) que aún no responde `beat_ack`: mientras no llegue el primero en ese socket, el invitado sigue mandando `ping` cada 5 s como hoy, y el anfitrión descarta el `beat` como tipo desconocido.
  - impacto: alto
- A4: Con el `beat_ack` el invitado ya no oye al anfitrión cada 5 s; para no quedarse colgado de un anfitrión mudo con el socket abierto, además del plazo de 15 s sin nada, se da por caído tras 45 s sin ningún mensaje del anfitrión (el `pong` de su `ping` cada 30 s).
- A5: Topes: 16 invitados con `join` (`MAX_GUESTS`, como hoy) y 16 sockets pendientes a la vez (`MAX_PENDING_GUESTS`); un pendiente se cierra a los 10 s (`JOIN_TIMEOUT_MS`) con `1008`.

## Criterios de aceptación

- AC1: CUANDO un invitado abre su socket en el Worker ENTONCES el anfitrión no recibe `open` hasta que el invitado envía su `join`, y entonces recibe `open` seguido del `msg` con ese `join`; CUANDO el primer mensaje no es un `join` ENTONCES el socket se cierra con `1008` sin avisar al anfitrión.
- AC2: CUANDO un socket de invitado no envía un `join` en 10 s ENTONCES el Durable Object lo cierra con `1008` y el anfitrión no recibe nada de él.
- AC3: CUANDO hay sockets pendientes ENTONCES no cuentan para `MAX_GUESTS` ni como miembros en `/turn`; CUANDO hay 16 pendientes ENTONCES un socket nuevo recibe `503`; CUANDO ya hay 16 invitados con `join` ENTONCES uno nuevo recibe `503` (y si se llena mientras estaba pendiente, su `join` cierra el socket con `1013`).
- AC4: CUANDO un invitado envía `{"type":"beat"}` ENTONCES recibe `{"type":"beat_ack"}` sin que el mensaje llegue al anfitrión (auto-respuesta, sin pasar por `webSocketMessage`).
- AC5: CUANDO un invitado de la app está conectado por internet ENTONCES manda `beat` cada 5 s y `ping` de aplicación cada 30 s una vez recibido el primer `beat_ack` (antes, `ping` cada 5 s); en la red local sigue con `ping` cada 5 s y sin `beat`.
- AC6: CUANDO el invitado web está conectado ENTONCES hace lo mismo que AC5.
- AC7: CUANDO un invitado por internet (app o web) deja de recibir todo mensaje 15 s ENTONCES se da por caído como hoy; CUANDO recibe `beat_ack` pero ningún mensaje del anfitrión en 45 s ENTONCES también.

## Diseño

- `room.ts`: el `Attachment` del invitado lleva `pending` y `at` (hora de llegada) hasta el `join`. `acceptGuest` cuenta por separado los pendientes y los unidos, acepta el socket sin avisar al anfitrión y programa la alarma a `at + JOIN_TIMEOUT_MS` si no hay una antes. En `webSocketMessage`, el primer mensaje de un pendiente se analiza: si `type === "join"` y hay plaza, quita `pending`, manda `open` y luego el `msg`; si no, cierra (`1008` o `1013`). `alarm()` con anfitrión cierra los pendientes vencidos y reprograma la siguiente. `openGuests()` (plazas, `/turn`, `host_lost`) excluye pendientes; cerrar un pendiente nunca manda `close` al anfitrión. El constructor fija `setWebSocketAutoResponse(new WebSocketRequestResponsePair(BEAT, BEAT_ACK))`.
- App: `SignalingClientDataSource` reconoce el socket de invitado por internet por su ruta (`/rooms/<id>/guest`); en ese caso, cada `heartbeatInterval` manda `beat` y el `ping` solo si aún no llegó un `beat_ack` o pasó `defaultCloudPingInterval` (30 s, constante del propio cliente, como `defaultConnectTimeout`). `beat_ack` se consume en el cliente (como `host_lost`) y renueva el plazo de 15 s pero no el del anfitrión (`defaultHostSilenceTimeout`, 45 s, solo tras el primer `beat_ack`). No hace falta tocar `signaling_message.dart`.
- Web: `session.ts` igual, con `BEAT`, `BEAT_ACK`, `CLOUD_PING_MS` y `HOST_SILENCE_MS`.

## Archivos

- modificar cloud/src/room.ts — sockets pendientes hasta el `join`, plazo de 10 s, topes y auto-respuesta del latido
- modificar cloud/test/worker.test.ts — pruebas de AC1–AC4 y el `join` en sus ayudas
- modificar cloud/test/handover.test.ts — el invitado de prueba envía su `join` antes de esperar el `open`
- modificar cloud/test/alias.test.ts — ídem
- modificar cloud/test/host_close.test.ts — ídem
- modificar cloud/guest/session.ts — `beat` cada 5 s, `ping` cada 30 s tras el primer `beat_ack`, plazo del anfitrión
- modificar cloud/test/session.test.ts — pruebas de AC6 y AC7 en la web
- modificar lib/features/room/data/datasources/signaling_client_datasource.dart — latido corto por internet
- crear test/features/room/data/cloud_guest_beat_test.dart — pruebas de AC5 y AC7 en la app
- modificar docs/protocolo.md — sockets pendientes, `beat`/`beat_ack` y nuevos plazos
- modificar cloud/README.md — tope de pendientes y cierre por falta de `join`

## Tareas

- [x] T1: Plazas solo tras el `join` y auto-respuesta del latido en el Durable Object
  - files: cloud/src/room.ts, cloud/test/worker.test.ts, cloud/test/handover.test.ts, cloud/test/alias.test.ts, cloud/test/host_close.test.ts
  - ac: AC1, AC2, AC3, AC4
  - verify: cd cloud && npm test
- [x] T2: Latido corto del invitado web
  - files: cloud/guest/session.ts, cloud/test/session.test.ts
  - ac: AC6, AC7
  - verify: cd cloud && npm test
- [x] T3: Latido corto del invitado de la app
  - files: lib/features/room/data/datasources/signaling_client_datasource.dart, test/features/room/data/cloud_guest_beat_test.dart
  - ac: AC5, AC7
  - verify: flutter test test/features/room/data/cloud_guest_beat_test.dart test/features/room/data/internet_room_test.dart
- [x] T4: Documentar el protocolo
  - files: docs/protocolo.md, cloud/README.md
  - ac: AC1, AC4, AC5
  - verify: flutter analyze

## Riesgos

- R1: Una app anterior con un Worker nuevo sigue mandando `ping` cada 5 s (llega al anfitrión como hoy): no ahorra, pero funciona.
- R2: Un anfitrión que se queda mudo con el socket abierto se nota a los 45 s en lugar de 15 s — normalmente el Durable Object nota antes el cierre de su relé y manda `host_lost`.

## Cierre

### Resumen

El Durable Object deja pendiente a cada socket de invitado hasta su `join`: no ocupa plaza, no cuenta para `/turn` y el anfitrión no recibe `open` hasta entonces (luego `open` y el `msg` con el `join`); sin `join` en 10 s o con otro primer mensaje se cierra con `1008`, con la sala llena con `1013`, y hay un tope de 16 pendientes. Responde `{"type":"beat"}` con `{"type":"beat_ack"}` por auto-respuesta. El invitado web y el de la app prueban el `beat` tras la primera respuesta del anfitrión y, con `beat_ack`, mandan `beat` cada 5 s y `ping` cada 30 s, dándose por caídos a los 15 s sin nada o a los 45 s sin el anfitrión. Pruebas: `cd cloud && npm test` (todas verdes) y `flutter test test/features/room/data` (verdes, con `cloud_guest_beat_test.dart` nuevo).

### Desviaciones

- Las constantes del latido de la app (`defaultCloudPingInterval`, `defaultHostSilenceTimeout`, `beatSignal`, `beatAck`) viven en `SignalingClientDataSource` en lugar de `network_constants.dart`, para que el corte quede en dos módulos.
- `cloud/README.md` se actualizó en T4 en vez de T1.
- El `beat` no sale al abrir el socket sino tras la primera respuesta del anfitrión (el `welcome`): así el `join` sigue siendo lo único que se envía al abrir.

### Decisiones

- Compatibilidad: sin `beat_ack` (Worker anterior o el punto de encuentro falso de las pruebas) el invitado sigue con `ping` cada 5 s; el `beat` de prueba llega al anfitrión, que lo descarta.
- Plazo de 45 s sin mensajes del anfitrión, para no quedar colgado de un anfitrión mudo ahora que el `beat_ack` mantiene vivo el plazo de 15 s.
- La alarma del Durable Object, mientras hay anfitrión, solo cierra pendientes vencidos y se reprograma al siguiente plazo.

### Pendientes

- Desplegar el Worker (no se desplegó: solo código y pruebas).
- Probar en teléfonos reales con el Worker desplegado (corte C9): que los invitados app y web entran, que el `beat_ack` llega y que una frecu larga no suelta a nadie.
