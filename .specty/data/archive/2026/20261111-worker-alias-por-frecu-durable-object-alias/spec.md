---
kind: standard
epic: 20261111-enlace-corto-de-la-frecu-por-internet
slice: C1
---

# Worker: alias por frecu (Durable Object `Alias`, reserva, envío al anfitrión, liberación al cerrar), datos públicos con `room_info`, `/a/<alias>` y `/<alias>` con vista previa, más los fixtures de protocolo

## Objetivo

El Worker le da a cada frecu por internet un alias corto (`7KQ2X9`) mientras está al aire, se lo manda al anfitrión y guarda el nombre y la nota que este publica. Con eso sirve `GET /a/<alias>` (el id de sala, el nombre y la nota) y `GET /<alias>`, la página del invitado con una vista previa «<nombre> · <nota>» para los chats. Es la base de los cortes C2 (app), C3 (invitado web) y C4 (landing).

## Fuera de alcance

- La app (`lib/`): recibir el alias, mandar `room_info` y compartir el enlace corto (C2).
- La página del invitado (`cloud/guest/`): resolver `/<alias>` con `/a/<alias>` y mostrar «Esta frecu no está al aire» (C3). Aquí `/<alias>` solo sirve `invitado.html` con las metas OG.
- La landing (`web/`) (C4).
- Desplegar el Worker: lo decide el usuario.
- Alias elegidos por el anfitrión o que sobrevivan al cierre de la frecu.

## Supuestos

- A1: Un Durable Object por alias (`idFromName(alias)`, SQLite) basta para reservarlo de forma única: sus peticiones se atienden de a una, así que leer y escribir la sala dueña no se cruza con otra reserva.
  - impacto: alto
- A2: La app anterior descarta los sobres sin `c` (`cloud_relay_datasource.dart` ignora el sobre si `c` no es texto), así que `{"t":"alias",…}` no le afecta.
- A3: La frecu se cierra cuando el anfitrión se va y nadie la toma: al vencer la gracia (anfitrión con turno), al caer sin turno (app anterior) o en la limpieza por inactividad. En esos tres puntos se libera el alias.
- A4: El nombre se guarda recortado a 60 caracteres y la nota es un entero de 0 a 23 (semitonos desde Do4, como `RoomNote`); otro valor se ignora.
- A5: La imagen de la vista previa es la de la landing, `https://frecu.app/og.png`.

## Criterios de aceptación

- AC1: CUANDO el anfitrión conecta su WebSocket a `/rooms/<id>/host` ENTONCES el Worker reserva para esa sala un alias único de 6 caracteres del alfabeto `23456789ABCDEFGHJKMNPQRSTUVWXYZ`, probando otro al azar si el elegido ya es de otra sala, y le manda `{"t":"alias","alias":"<alias>"}`. Si el anfitrión se reconecta o llega un sucesor con el mismo id de sala, recibe el mismo alias.
- AC2: CUANDO la frecu se cierra (vence la gracia sin sucesor, cae un anfitrión sin turno o se limpia por inactividad) ENTONCES el alias se libera: `GET /a/<alias>` responde 404 y otra sala puede reservarlo.
- AC3: CUANDO el anfitrión manda `{"t":"room_info","name":…,"n":…}` ENTONCES el Worker lo guarda sin reenviarlo a los invitados, y `GET /a/<alias>` (sin importar mayúsculas) responde JSON `{"room":"<id>","name":…,"n":…}` sin caché, sin el código ni otros datos. Si el alias no existe responde 404, y si está mal formado, 400.
- AC4: CUANDO alguien pide `GET /<alias>` (también en minúsculas) ENTONCES el Worker sirve `invitado.html` con su CSP y `og:title` «<nombre> · <nota>» (la nota como Mi₅), `og:description` «Te invitaron a una frecu. Entra desde el navegador o con la app Frecu.» y `og:image` de la marca, todo escapado. Si el alias no existe, la página se sirve igual con el título «Frecu». Las rutas fijas (`j`, `a`, `rooms`) se evalúan antes.

## Diseño

- **`cloud/src/alias.ts`:**
  - Clase `Alias` (Durable Object SQLite, `idFromName(alias)`) con `claim(roomId)` (reserva si está libre o ya es de esa sala), `release(roomId)` (libera solo si es de esa sala) y `roomId()`.
  - Funciones `randomAlias()` (`crypto.getRandomValues` con rechazo para no sesgar los 31 símbolos), `normalizeAlias(text)` (mayúsculas y validación), `reserveAlias(ns, roomId, next = randomAlias)` (hasta 8 intentos) y `releaseAlias(ns, alias, roomId)`.
- **`cloud/src/room.ts`:**
  - Al aceptar al anfitrión guarda el id de la sala (de la ruta), reserva el alias si no tiene uno y le manda `alias`. Si la reserva falla, el anfitrión entra igual y sin alias.
  - `room_info` del anfitrión se valida y se guarda (`info`). Nuevo método `publicInfo()` devuelve `{ room, alias, name?, n? }`.
  - Al cerrarse la frecu (A3) libera el alias y borra `info`.
- **`cloud/src/index.ts`:**
  - `GET /a/<alias>` consulta el `Alias` y la `Room`; si la sala ya no tiene ese alias, lo libera y responde 404.
  - `GET|HEAD /<alias>` sirve la página del invitado con `HTMLRewriter`: cambia `<title>` y añade `og:type`, `og:site_name`, `og:title`, `og:description`, `og:image` y `twitter:card` al `<head>`, con los atributos escapados. La nota usa los nombres en español de `noteFromSemitone` (`cloud/guest/invite.ts`) y la octava en subíndice. `Cache-Control: no-store`, porque un alias cambia de frecu.
- **`cloud/wrangler.toml`:** binding `ALIAS` y migración `v2` con `new_sqlite_classes = ["Alias"]`.
- **Fixtures:** `cloud/test/fixtures/protocolo/alias.json` y `room_info.json`, para la prueba de Dart de C2.

## Archivos

- crear cloud/src/alias.ts — Durable Object `Alias` y funciones de reserva, liberación y formato del alias
- modificar cloud/src/index.ts — exportar `Alias` y las rutas `/a/<alias>` y `/<alias>` con las metas OG
- modificar cloud/src/room.ts — reservar y mandar el alias, guardar `room_info`, `publicInfo()` y liberar el alias al cerrar
- modificar cloud/wrangler.toml — binding `ALIAS` y migración `v2`
- modificar cloud/worker-configuration.d.ts — `ALIAS` en `Env` (generado con `wrangler types`)
- crear cloud/test/alias.test.ts — pruebas de AC1–AC4
- modificar cloud/test/worker.test.ts — el anfitrión de prueba consume el sobre `alias` al conectar
- modificar cloud/test/handover.test.ts — el anfitrión de prueba consume el sobre `alias` al conectar
- crear cloud/test/fixtures/protocolo/alias.json — sobre `alias` de contrato
- crear cloud/test/fixtures/protocolo/room_info.json — sobre `room_info` de contrato
- modificar cloud/README.md — contrato: rutas `/a/<alias>` y `/<alias>`, sobres `alias` y `room_info`
- modificar docs/protocolo.md — sobres `alias` y `room_info` del modo internet

## Tareas

- [x] T1: Durable Object `Alias` con reserva única y su binding
  - files: cloud/src/alias.ts, cloud/src/index.ts, cloud/wrangler.toml, cloud/worker-configuration.d.ts, cloud/test/alias.test.ts
  - ac: AC1
  - verify: cd cloud && npm run typecheck && npm test
- [x] T2: La sala reserva y manda el alias, guarda `room_info` y libera el alias al cerrar
  - files: cloud/src/room.ts, cloud/test/alias.test.ts, cloud/test/worker.test.ts, cloud/test/handover.test.ts, cloud/test/fixtures/protocolo/alias.json, cloud/test/fixtures/protocolo/room_info.json
  - ac: AC1, AC2, AC3
  - verify: cd cloud && npm run typecheck && npm test
- [x] T3: Rutas `/a/<alias>` y `/<alias>` con vista previa, y su documentación
  - files: cloud/src/index.ts, cloud/test/alias.test.ts, cloud/README.md, docs/protocolo.md
  - ac: AC2, AC3, AC4
  - verify: cd cloud && npm run typecheck && npm test && npx wrangler deploy --dry-run

## Riesgos

- R1: Un alias reservado cuya sala nunca lo guardó (falla entre la reserva y el guardado) quedaría ocupado — `GET /a/<alias>` lo libera al ver que la sala no lo reconoce.
- R2: Las pruebas que leen el primer mensaje del anfitrión ahora reciben antes el sobre `alias` — sus ayudantes `connectHost` lo consumen y lo comprueban.

## Cierre

### Resumen

El Worker reserva para cada frecu por internet un alias de 6 caracteres en el Durable Object `Alias` (SQLite, binding `ALIAS`, migración `v2`), se lo manda al anfitrión con `{"t":"alias",…}` al conectar (el mismo al reconectar o en un traspaso) y lo libera al cerrarse la frecu. Guarda el `room_info` del anfitrión sin reenviarlo y sirve `GET /a/<alias>` (JSON sin caché) y `GET /<alias>` (página del invitado con título y metas OG escapados por `HTMLRewriter`). Fixtures `alias.json` y `room_info.json` para la prueba de Dart de C2. Verificado con `npm run typecheck`, `npm test` (211 pruebas) y `npx wrangler deploy --dry-run`.

### Desviaciones

- `webSocketMessage` de `Room` y el `fetch` del Worker se dividieron en funciones más pequeñas (`onHostEnvelope`, `parseEnvelope` y una tabla de rutas fijas) para cumplir el límite de complejidad de `specty check`. El comportamiento de las rutas existentes no cambia.
- Se añadió el término «Alias» a `docs/dominio.md`.

### Decisiones

- El alias se reserva antes de responder el 101, así llega como primer mensaje del anfitrión; si la reserva falla, el anfitrión entra sin alias.
- La vista previa usa los nombres de nota en español (`noteFromSemitone` y `esc` de `cloud/guest/invite.ts`), la octava en subíndice y `og:image` `https://frecu.app/og.png`. Sin datos, el título es «Frecu».
- `GET /a/<alias>` omite `name` y `n` si el anfitrión no mandó `room_info` (app anterior) y libera el alias si la sala ya no lo reconoce.

### Pendientes

- Desplegar el Worker con la migración `v2` (lo decide el usuario).
- C2 (app), C3 (invitado web) y C4 (landing) de la épica.
- `dart format --set-exit-if-changed .` falla en develop en 4 archivos de Dart ajenos a este cambio; `specty check` sin `--changed` lo reporta.
