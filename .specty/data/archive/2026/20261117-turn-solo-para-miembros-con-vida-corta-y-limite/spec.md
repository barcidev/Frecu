---
kind: standard
epic: 20261117-eficiencia-seguridad-del-worker-y-diagnostico
slice: C4
---

# TURN solo para miembros, con vida corta y límite por IP (`cloud/src/index.ts`, `cloud/src/turn.ts`, `cloud/src/room.ts`, `cloud/wrangler.toml`, `cloud/guest/call.ts`, pruebas en `cloud/test/`, `docs/protocolo.md` y `cloud/README.md` con el corte de compatibilidad)

## Objetivo

Que el Worker solo entregue credenciales TURN a quien está en la frecu (su IP tiene un socket abierto en la sala), que esas credenciales venzan en horas y no en un día, y que una misma IP no pueda pedir sin límite. El invitado web pide TURN después de entrar, con un reintento.

## Fuera de alcance

- Plazas solo tras el `join` y latido con auto-respuesta (C5).
- Renovar las credenciales al reconectar en frecus de más de 4 h (queda como pendiente, R1 de la épica).
- Cambios en la app instalada: ya pide TURN tras el `welcome`.
- Desplegar el Worker.

## Supuestos

- A1: «Miembro» = la IP de `POST /rooms/<id>/turn` (`CF-Connecting-IP`) da el mismo hash (16 hex de SHA-256, el `k` que ya recibe el anfitrión) que la de un socket abierto de la sala: el anfitrión vigente (no retirado) o un invitado no cerrado. El hash se guarda en el `Attachment` del socket al aceptarlo.
  - impacto: alto
- A2: Vida de las credenciales: `TURN_TTL_SECONDS` (variable del Worker en `wrangler.toml`), 14400 (4 h) por defecto; un valor ausente o no válido usa 14400, y se acota entre 60 s y 86400 s.
- A3: Límite por IP con el binding de Rate Limiting de Workers `TURN_LIMITER` (`[[ratelimits]]`, 10 por 60 s, clave = IP); miniflare lo emula en las pruebas. Se comprueba antes de despertar a la sala.
- A4: Corte de compatibilidad: tras desplegar, un anfitrión conectado antes (su socket hibernado no tiene hash) recibe 403 en `/turn` hasta reconectar, y un invitado web en caché que pide en paralelo al abrir el socket puede recibir 403; ambos caen al STUN de Cloudflare como hoy cuando TURN falla.
  - impacto: alto

## Criterios de aceptación

- AC8: CUANDO llega `POST /rooms/<id>/turn` desde una IP sin WebSocket abierto en esa sala ENTONCES responde 403 sin pedir credenciales a Cloudflare; CUANDO viene de la IP del anfitrión (también el que toma la frecu en un traspaso) o de un invitado conectado ENTONCES responde 200 con credenciales pedidas con `ttl` = `TURN_TTL_SECONDS` (14400 por defecto).
- AC9: CUANDO una misma IP supera 10 peticiones por minuto a `/turn` ENTONCES responde 429 y no pide credenciales a Cloudflare.
- AC10: CUANDO el invitado web entra a una frecu ENTONCES pide TURN después del `welcome` (socket ya abierto), con un reintento a 1 s si recibe 403, y obtiene las credenciales; la app instalada, que pide tras el `welcome`, sigue obteniéndolas sin cambios.

## Diseño

- `room.ts`: `ipKey(ip)` (16 hex de SHA-256) exportada; `acceptHost` y `acceptGuest` guardan `k` en el `Attachment`; RPC `turnAccess(ip)` → `"member" | "stranger" | "no_host"`.
- `index.ts`: `POST /turn` → `TURN_LIMITER.limit({ key: ip })` (429) → `room.turnAccess(ip)` (404 sin anfitrión, 403 con `console.warn` para medir la tasa, R2) → `turnCredentials(env)`.
- `turn.ts`: `turnTtl(env)` lee `TURN_TTL_SECONDS`.
- `call.ts`: la promesa de servidores ICE se crea al primer `welcome` (la usan la malla y el audio compartido); `retryForbidden(fetch, clock)` repite una vez tras 1 s si la respuesta es 403.

## Archivos

- modificar cloud/src/room.ts — hash de IP en el `Attachment` y `turnAccess`
- modificar cloud/src/index.ts — límite por IP y pertenencia antes de pedir TURN
- modificar cloud/src/turn.ts — `ttl` desde `TURN_TTL_SECONDS`
- modificar cloud/wrangler.toml — `[vars]` `TURN_TTL_SECONDS` y `[[ratelimits]]` `TURN_LIMITER`
- modificar cloud/worker-configuration.d.ts — tipos de `TURN_LIMITER` y `TURN_TTL_SECONDS` en `Env`
- modificar cloud/test/worker.test.ts — pruebas de 403, 200 de miembros, `ttl` y 429
- modificar cloud/guest/call.ts — pedir TURN tras el `welcome` con reintento ante 403
- crear cloud/test/call_turn.test.ts — prueba del reintento ante 403
- modificar docs/protocolo.md — `/turn` solo para miembros, 4 h y límite
- modificar cloud/README.md — tabla de rutas, variable, binding y corte de compatibilidad

## Tareas

- [x] T1: TURN solo para miembros, con vida corta y límite por IP en el Worker
  - files: cloud/src/room.ts, cloud/src/index.ts, cloud/src/turn.ts, cloud/wrangler.toml, cloud/worker-configuration.d.ts, cloud/test/worker.test.ts
  - ac: AC8, AC9
  - verify: npm --prefix cloud run typecheck && npm --prefix cloud test
- [x] T2: El invitado web pide TURN tras el `welcome`, con un reintento ante 403
  - files: cloud/guest/call.ts, cloud/test/call_turn.test.ts
  - ac: AC10
  - verify: npm --prefix cloud run typecheck && npm --prefix cloud test
- [x] T3: Documentar el protocolo y el corte de compatibilidad
  - files: docs/protocolo.md, cloud/README.md
  - ac: AC8, AC9, AC10
  - verify: npm --prefix cloud test

## Riesgos

- R1: La IP del socket y la del `POST` difieren (IPv4/IPv6, NAT de operador) → 403 y solo STUN — se registra cada 403 con `console.warn` para medir la tasa.
- R2: Un anfitrión conectado antes del despliegue no tiene hash hasta reconectar — documentado en el corte de compatibilidad; cae a STUN.

## Cierre

### Resumen

`POST /rooms/<id>/turn` pasa primero por el límite `TURN_LIMITER` (10 por minuto por IP, `429` con `Retry-After: 60`) y después por `Room.turnAccess(ip)`, que solo da paso si el hash de la IP coincide con el de un socket abierto (anfitrión vigente o invitado que no se fue; `403` con `console.warn` si no, `404` sin anfitrión). Las credenciales se piden con `ttl` = `TURN_TTL_SECONDS` (14400). El invitado web pide TURN al recibir el `welcome`, con un reintento a 1 s ante `403`. Protocolo y README documentan el cambio y el corte de compatibilidad. 273 pruebas del Worker y typecheck en verde.

### Desviaciones

- `LazyIceServers` vive en `cloud/guest/mesh.ts` (S1) y no en `call.ts`: la prueba que importaba `call.ts` arrastraba la UI con DOM al typecheck del Worker. `call.ts` solo la usa.
- `cloud/worker-configuration.d.ts` se regeneró con `npx wrangler types` en T3 (S2), además de la edición de T1.
- Se quitó `Room.hasHost`, que solo usaba `/turn`.

### Decisiones

- El límite va antes de consultar la sala para no despertar al Durable Object con peticiones de sobra.
- El `k` que recibe el anfitrión en `open` y el de `/turn` salen de la misma función (`ipKey`).
- `TURN_TTL_SECONDS` se acota entre 60 s y 24 h; un valor inválido usa 4 h.

### Pendientes

- Renovar las credenciales al reconectar en frecus de más de 4 h (anotado en la memoria de Specty).
- Desplegar el Worker y revisar la tasa de `403` por IP distinta (anotado; el despliegue no forma parte de este corte).
