---
kind: standard
epic: 20261203-auditoria-v1-correcciones
slice: C1
allowedDependencies:
  - ws
---

# Endurecimiento del Worker frecu-cloud

## Objetivo

Endurecer la seguridad, estabilidad, rendimiento y observabilidad del Worker `frecu-cloud` (Cloudflare Workers + Durable Objects) cubriendo los hallazgos SEC-001, SEC-002, SEC-003, SEC-005, SEC-009 (parte cloud), SEC-010, SEC-014 (build sin sourcemaps y flag `ALLOW_DIAG`), SEC-015 (parte cloud), SEC-016 (`ws`), PERF-001, FUNC-003 y OPS-001 de la auditoría v1.0.

## Fuera de alcance

- Cambios en el cliente invitado web (`cloud/guest/*.ts`), el sitio público (`web/`), Flutter/Dart (`lib/`), Android (`android/`), iOS (`ios/`) o documentación (`docs/`), cubiertos en otros cortes de la épica (como C6).
- Despliegue efectivo en Cloudflare (`wrangler deploy`) o alta de secretos en la cuenta.

## Supuestos

- A1: Los clientes móviles nativos (en cortes paralelos de la épica) enviarán el secreto del anfitrión en `Authorization: Bearer <secret>` y emitirán sobres `admit`, `handover` y `successors` al Durable Object `Room`.
  - impacto: alto
- A2: La habilitación de diagnóstico en staging (`env.ALLOW_DIAG === "1"`) se expone en `guestPage` mediante el atributo `data-debug="1"` en `<html>` (sin scripts en línea) para preservar `script-src 'self'` de la CSP; el corte C6 lo consumirá en `cloud/guest/`.

## Criterios de aceptación

- AC1: CUANDO un cliente conecta a `/rooms/<id>/host`, `/rooms/<id>/guest`, `/a/<alias>` o `/<alias>` excediendo los límites configurados (`ROOM_LIMITER` 20/min, `ALIAS_LIMITER` 30/min) ENTONCES el Worker responde `429` con `Retry-After` antes de despertar los Durable Objects; `TURN_TTL_SECONDS` es `3600` y `POST /rooms/<id>/turn` solo devuelve `200` al anfitrión vigente o a invitados marcados con `{"t":"admit","c":"<connId>"}` (nunca pendientes ni no admitidos).
- AC2: CUANDO un invitado se conecta a `/guest` con cabecera `Origin` ENTONCES `open` incluye `"w":true` (omitido sin `Origin`); en `/host` se rechazan saltos `term > current + 1` con `409`, se exige `handover` previo con `nextHash` en tiempo constante si el anfitrión sigue vivo fuera de gracia (si no, `409`), y en gracia se aceptan `SECRET_KEY`, `HANDOVER_KEY` o hasta 16 hashes registrados por `successors`, rotando `SECRET_KEY` y limpiando `HANDOVER_KEY` y `SUCCESSORS_KEY` al concretarse el relevo.
- AC3: CUANDO un invitado envía `join` ENTONCES `open` lleva `k` igual al hash de red `n` (prefijo `/64` en IPv6) y si el anfitrión cierra `>= 15` invitados no admitidos en 60 s la sala pausa nuevos `/guest` (`429` con `Retry-After: 30`) y `join` pendientes (`4029`) durante 30 s.
- AC4: CUANDO se solicita `GET /.well-known/assetlinks.json` ENTONCES las huellas SHA-256 se leen y validan desde `env.ANDROID_CERT_SHA256`, quedando vacío en producción y con la huella debug solo en `[env.staging.vars]`.
- AC5: CUANDO se inspecciona `cloud/wrangler.toml` ENTONCES fija `workers_dev = false`, `preview_urls = false` y define `[env.staging]` completo (ruta `staging-join.frecu.app`, `durable_objects`, `ratelimits` y `vars` con `ANDROID_CERT_SHA256` debug y `ALLOW_DIAG = "1"`).
- AC6: CUANDO se conecta a `/rooms/<id>/host` ENTONCES el secreto solo se acepta en `Authorization: Bearer <secret>` (devuelve `401` si falta o si solo llega en `?secret=`) y las comparaciones de hash SHA-256 usan `crypto.subtle.timingSafeEqual` sobre 32 bytes.
- AC7: CUANDO se ejecuta `npm run build` en `cloud/` ENTONCES no se genera `build/public/invitado.js.map` y se eliminan `.map` previos; además `guestPage` solo añade `data-debug="1"` en `<html>` cuando `env.ALLOW_DIAG === "1"`.
- AC8: CUANDO el Worker o sus assets responden (incluidos errores `400/401/403/404/409/410/426/429/502/503`) ENTONCES incluyen `Strict-Transport-Security: max-age=31536000; includeSubDomains` y `X-Content-Type-Options: nosniff`; los upgrades WebSocket rechazan `Origin` no permitido con `403`, y `GET /invitado.html` devuelve `404` mediante `run_worker_first`.
- AC9: CUANDO se ejecutan `npm audit` y `osv-scanner` sobre `cloud/package-lock.json` ENTONCES `ws` resuelve `GHSA-37g9-w4hg-h9qr` con 0 vulnerabilidades.
- AC10: CUANDO se piden credenciales TURN a Cloudflare ENTONCES `fetch` usa `AbortSignal.timeout(4000)` devolviendo `502` al expirar; `Room` omite escrituras redundantes en `ensureAlias` y `room_info`; y `GET /<alias>` usa caché breve de 5 s en `caches.default` de forma segura.
- AC11: CUANDO una petición incluye la cabecera `X-Frecu-App-Version` con semver menor a `env.MIN_APP_VERSION` ENTONCES el Worker responde `426 Upgrade Required` con JSON `{"error":"upgrade_required","minVersion":"..."}`.
- AC12: CUANDO se consulta `GET /healthz` ENTONCES el Worker responde `200` `{"ok":true}` con `Cache-Control: no-store` sin despertar DOs; y `GET /<alias>` para un alias inexistente devuelve `404` con `Cache-Control: public, max-age=10` manteniendo el HTML del invitado.

## Archivos

- modificar cloud/wrangler.toml — rate limiters, TURN_TTL_SECONDS=3600, ANDROID_CERT_SHA256, MIN_APP_VERSION, ALLOW_DIAG, workers_dev=false, run_worker_first y env.staging
- modificar cloud/worker-configuration.d.ts — actualizar tipos de Env con bindings y variables nuevas
- modificar cloud/package.json — quitar --sourcemap de build:js, limpiar .map y agregar override de ws>=8.22.3
- modificar cloud/package-lock.json — actualizar resolución de ws para corregir GHSA-37g9-w4hg-h9qr
- modificar cloud/guest/_headers — agregar Strict-Transport-Security
- modificar cloud/src/room.ts — admit, turnAccess, Origin w, handover/successors/checkTerm, k=n??k, lockout 15/min 30s, Bearer + timingSafeEqual y evitar storage.put redundantes
- modificar cloud/src/index.ts — ROOM_LIMITER, ALIAS_LIMITER, HSTS/nosniff global, validación Origin WS, 404 /invitado.html, caché 5s GET /<alias>, ALLOW_DIAG data-debug, X-Frecu-App-Version 426, /healthz y 404 en alias inexistente
- modificar cloud/src/turn.ts — AbortSignal.timeout(4000) y DEFAULT_TURN_TTL_SECONDS=3600
- modificar cloud/src/app_links.ts — leer y validar huellas SHA-256 desde env.ANDROID_CERT_SHA256
- modificar cloud/test/worker.test.ts — adaptar a Bearer, admit, k=n, TTL 3600 y aislamiento de IPs
- modificar cloud/test/handover.test.ts — adaptar a Bearer y flujo autorizado de handover/sucesores
- modificar cloud/test/host_close.test.ts — adaptar a Bearer y aislamiento de IPs
- modificar cloud/test/turn_network.test.ts — adaptar a Bearer y admit
- modificar cloud/test/alias.test.ts — adaptar a Bearer, aislamiento de IPs y 404 en alias inexistente
- modificar cloud/test/app_links.test.ts — adaptar y probar env.ANDROID_CERT_SHA256
- crear cloud/test/hardening.test.ts — pruebas de SEC-001..016, PERF-001, FUNC-003 y OPS-001

## Tareas

- [x] T1: Configurar Wrangler, headers de assets, build sin sourcemaps y parche de `ws`
  - files: cloud/wrangler.toml, cloud/worker-configuration.d.ts, cloud/package.json, cloud/package-lock.json, cloud/guest/_headers
  - ac: AC1, AC4, AC5, AC7, AC8, AC9
  - verify: cd cloud && npm audit && npm run build && test ! -f build/public/invitado.js.map
- [x] T2: Endurecer Durable Object `Room` y adaptar sus pruebas de sala, traspaso y TURN
  - files: cloud/src/room.ts, cloud/test/worker.test.ts, cloud/test/handover.test.ts, cloud/test/host_close.test.ts, cloud/test/turn_network.test.ts
  - ac: AC1, AC2, AC3, AC6, AC10
  - verify: cd cloud && npm run typecheck
- [x] T3: Endurecer Worker (`index.ts`, `turn.ts`, `app_links.ts`) y adaptar pruebas de alias y App Links
  - files: cloud/src/index.ts, cloud/src/turn.ts, cloud/src/app_links.ts, cloud/test/alias.test.ts, cloud/test/app_links.test.ts
  - ac: AC1, AC4, AC7, AC8, AC10, AC11, AC12
  - verify: cd cloud && npm run typecheck && npm test
- [x] T4: Añadir suite dedicada de pruebas de endurecimiento del Worker
  - files: cloud/test/hardening.test.ts
  - ac: AC1, AC2, AC3, AC4, AC5, AC6, AC7, AC8, AC9, AC10, AC11, AC12
  - verify: cd cloud && npm run typecheck && npm test && npm audit && test ! -f build/public/invitado.js.map

## Cierre

### Resumen

Se endureció el Worker `frecu-cloud` cubriendo los hallazgos SEC-001, SEC-002, SEC-003, SEC-005, SEC-009 (cloud), SEC-010, SEC-014 (build sin sourcemaps y `ALLOW_DIAG`), SEC-015 (cloud), SEC-016 (`ws`), PERF-001, FUNC-003 y OPS-001. Se añadieron `ROOM_LIMITER` y `ALIAS_LIMITER`, TTL TURN de 3600 s con `AbortSignal.timeout(4000)`, admisión explícita `admit` para TURN, autenticación Bearer con `crypto.subtle.timingSafeEqual`, control estricto de turnos/relevos (`handover`, `successors` hasta 16, marca `w: true` por `Origin`), hash de prefijo `/64` con lockout 15/min -> 30 s, huellas `ANDROID_CERT_SHA256` por entorno, entorno `[env.staging]` con `workers_dev = false`, HSTS + `nosniff` en todas las respuestas HTTP, validación de `Origin` WebSocket, `404` en `/invitado.html` y alias inexistentes, caché breve de 5 s en `GET /<alias>`, `X-Frecu-App-Version` (`426`) y `GET /healthz`.

### Desviaciones

- Se extrajo `cloud/src/room_auth.ts` (solicitud de alcance S1 aprobada en T2) para mantener `cloud/src/room.ts` por debajo del límite de 500 líneas y de complejidad ciclomática <= 10.

### Decisiones

- `ALLOW_DIAG = "1"` en staging se propaga al invitado web mediante el atributo `data-debug="1"` en `<html>` vía `HTMLRewriter`, evitando scripts en línea y conservando `script-src 'self'` de la CSP.
- En producción (`ANDROID_CERT_SHA256 = ""`), `/.well-known/assetlinks.json` devuelve `[]` para no exponer la huella debug ni declaraciones sin certificado.
- En `GET /<alias>`, el caché en `caches.default` usa `public, max-age=5` en copia clonada y conserva `Cache-Control: no-store` para alias activos (200) y `public, max-age=10` para alias inexistentes (404).

### Pendientes

- Los clientes móviles (cortes paralelos) deben enviar el secreto del anfitrión en `Authorization: Bearer <secret>` y los sobres `admit`, `handover` y `successors`.
- El corte C6 (`20261203-c6-guest-web-privacidad`) leerá `data-debug="1"` en `<html>` para habilitar `relay=1`/`?diag=1` solo en staging/local y cubrirá las partes de invitado web y `frecu-web`.
- Configurar `ANDROID_CERT_SHA256` con la huella SHA-256 de Play App Signing antes del despliegue final a producción.
