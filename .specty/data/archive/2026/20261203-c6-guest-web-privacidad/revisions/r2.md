---
kind: standard
epic: 20261203-auditoria-v1-correcciones
slice: C6
---

# Endurecimiento del invitado web, frecu-web y politica de privacidad

## Objetivo

Corregir los hallazgos de auditoria v1.0 correspondientes al invitado web (`cloud/guest`), al sitio publico (`web/`) y a la politica de privacidad (`docs/privacidad.md` y `web/public/privacidad.html`): aislar `frecu-web` en entorno staging sin `workers_dev`/`preview_urls` (`SEC-009`), desactivar flags de depuracion (`relay=1`, `?diag=1`) en produccion y aplicar debounce a la escritura de diagnostico (`SEC-014`), añadir HSTS y `camera=(self)` en `/unirse.html` (`SEC-015`), acotar las colas `pendingIce` y `early` a 128 entradas por par (`SEC-017`), limpiar el mapa global `STATES` al desmontar `RoomScreen` (`PERF-002`), renovar credenciales TURN cada 50 minutos y al reconectar (`rejoined`) en el invitado web (`FUNC-001`), y alinear la politica de privacidad y el copy de la landing con el comportamiento real de la v1.0 (`STORE-001`).

## Fuera de alcance

- Cambios en el Worker `cloud/src/**`, `cloud/wrangler.toml`, `cloud/package*.json` o `cloud/guest/_headers` (cubiertos en C1/C2).
- Cambios en la app Flutter (`lib/`, `android/`, `ios/`) o en otros documentos de `docs/` (cubiertos en C3/C4/C5/C7).
- Modificacion de enlaces finales a Google Play o App Store mientras la app no este publicada.

## Supuestos

- A1: El TTL de credenciales TURN en produccion es de 1 hora (fijado en C1), por lo que renovar cada 50 minutos (`3_000_000` ms) mantiene un margen seguro de 10 minutos.
- A2: En entornos de depuracion (`document.documentElement.dataset.debug === "1"`, `localhost`, `127.0.0.1` o hosts `staging-*`), `relay=1` y `?diag=1` siguen habilitados para pruebas manuales; en produccion (`join.frecu.app`) quedan bloqueados por URL, y el diagnostico solo se activa si el desarrollador fija `frecu.diag=1` explicitamente por consola.
- A3: `web/verificar.sh` debe aceptar `Permissions-Policy: camera=(self)` tanto en `/unirse` como en `/unirse.html` para que la suite de verificacion del sitio pase tras `SEC-015`.

## Criterios de aceptación

- AC1: CUANDO se inspecciona `web/wrangler.jsonc` ENTONCES declara `"workers_dev": false`, `"preview_urls": false` y un entorno `"env": { "staging": ... }` con ruta `staging.frecu.app` y assets `./public`.
- AC2: CUANDO se inspecciona `web/public/_headers` ENTONCES `/*` envia `Strict-Transport-Security: max-age=31536000; includeSubDomains` y tanto `/unirse` como `/unirse.html` sobrescriben `Permissions-Policy` con `camera=(self)` manteniendo `microphone=(), geolocation=(), interest-cohort=()`.
- AC3: CUANDO se abre el invitado web en produccion (p. ej. `join.frecu.app` sin `data-debug="1"`) con `?diag=1` o `relay=1` en consulta o fragmento ENTONCES `relayAllowed` devuelve `false` y `diagEnabled`/`enableDiag` ignoran `?diag=1` sin escribir `frecu.diag` en `localStorage`; CUANDO el entorno es `localhost`, `127.0.0.1`, `staging-*` o tiene `data-debug="1"` ENTONCES ambos flags se permiten.
- AC4: CUANDO `DiagLog.log()` recibe multiples eventos ENTONCES no escribe sincronamente en `storage` en cada llamada sino con debounce de 2000 ms, y CUANDO ocurre `pagehide`, `beforeunload`, `flush()` o `Call.end()` ENTONCES los eventos pendientes se persisten de inmediato.
- AC5: CUANDO llegan mas de 128 candidatos ICE antes de la descripcion remota en `Mesh` o `SharedAudio`, o mas de 128 mensajes de senalizacion tempranos de un mismo par en `Call` (`early`), ENTONCES se conservan como maximo 128 entradas por par y se descarta el exceso sin error.
- AC6: CUANDO se crea estado con `st()` en `web/public/vendor/components.js` y se hidrata o se desmonta `RoomScreen` (`destroy()`), ENTONCES las claves correspondientes se eliminan de `STATES` para que el mapa no crezca indefinidamente entre entradas y salidas de sala.
- AC7: CUANDO el invitado web permanece en una frecu durante 50 minutos (`3_000_000` ms) o recibe `rejoined` ENTONCES solicita nuevas credenciales a `POST /rooms/<id>/turn` y, si contienen TURN, actualiza `mesh.setIceServers(servers)` y `share.setIceServers(servers)`; CUANDO la llamada termina (`Call.end()` / `iceServers.stop()`) ENTONCES el temporizador queda cancelado.
- AC8: CUANDO se consulta `docs/privacidad.md` y la pagina regenerada `web/public/privacidad.html` ENTONCES declaran explicitamente audio compartido (`mediaProjection` / `AudioPlaybackCapture`), Google ML Kit (`mobile_scanner`), Firebase Crashlytics en compilaciones de produccion si esta habilitado y uso de `localStorage` en `frecu.app` y `join.frecu.app`; y CUANDO se inspeccionan `web/public/index.html` y `web/public/landing.js` ENTONCES no mencionan "Frecu Pro" ni exigen registro para frecus por internet, y `python3 web/generar_privacidad.py --comprobar` y `bash web/verificar.sh` pasan sin errores.

## Diseño

- **Entorno de depuracion y diagnostico (`cloud/guest/diag.ts`):** Se exporta `isDebugEnvironment(env?: DebugEnv)` comprobando `debugAttr === "1"` o `hostname` igual a `"localhost"`, `"127.0.0.1"` o con prefijo `"staging-"`. `diagEnabled` y `enableDiag` solo honran `?diag=1` (y persisten `frecu.diag`) en entorno de depuracion; la marca previa en `localStorage` sigue habilitando diagnostico por consola. `DiagLog` usa `Clock` con debounce `DIAG_SAVE_DEBOUNCE_MS = 2_000`, expone `flush()` y `enableDiag` engancha `pagehide` y `beforeunload` en `target` (si soporta `addEventListener`). `diag.flush()` permite volcar al cerrar `Call`.
- **Relay y colas acotadas (`cloud/guest/mesh.ts`, `cloud/guest/share.ts`, `cloud/guest/call.ts`):** Se exporta `relayAllowed(hash, search, env?)` que combina `isDebugEnvironment(env) && relayRequested(hash, search)` y se usa en `Call` en lugar de `relayRequested` directo. Se exporta `MAX_PENDING_ICE = 128` aplicado en `Mesh.addIce`, `SharedAudio.onIce` y en la clase `BoundedSignalQueue` usada por `Call.early` (indexada por `message.from`).
- **Renovacion TURN (`cloud/guest/mesh.ts`, `cloud/guest/share.ts`, `cloud/guest/call.ts`):** Se exporta `TURN_REFRESH_MS = 3_000_000`. `Mesh.setIceServers(servers)` y `SharedAudio.setIceServers(servers)` actualizan los servidores usados en enlaces nuevos o rehechos. `LazyIceServers` acepta un callback `onRefresh`, programa renovaciones periodicas con `setTimeout` encadenado tras el primer fetch, expone `refresh()` (usado en `Call.rejoined`) y `stop()` (usado en `Call.end()`), y no sobrescribe credenciales existentes si una renovacion devuelve solo STUN sin TURN. `Call.buildExtras()` entrega las credenciales mas recientes a `SharedAudio`.
- **Limpieza de `STATES` (`web/public/vendor/components.js`, `cloud/guest/ui/room.ts`):** `components.js` expone `releaseState(id)` y borra `cv.dataset.st` de `STATES` al hidratar (`hydrate`). `RoomScreen` registra los ids creados por `st(this.mesh)` y `st(this.ptt)` y los libera con `releaseState` en `destroy()`.
- **Configuracion web, privacidad y landing (`web/` y `docs/privacidad.md`):** Se endurecen `web/wrangler.jsonc`, `web/public/_headers` y `web/verificar.sh`; se actualiza `docs/privacidad.md` (ES/EN), se regenera `web/public/privacidad.html` con `web/generar_privacidad.py` y se ajusta el copy de `web/public/index.html` y `web/public/landing.js`.

## Archivos

- modificar cloud/guest/diag.ts — gating de entorno debug para `?diag=1`, debounce de 2000 ms en `DiagLog` y `flush` en `pagehide`/`beforeunload` (SEC-014)
- modificar cloud/guest/mesh.ts — `relayAllowed` con gating debug (SEC-014), tope de 128 en `pendingIce` y `BoundedSignalQueue` (SEC-017), `Mesh.setIceServers` y renovacion TURN cada 50 min en `LazyIceServers` (FUNC-001)
- modificar cloud/guest/share.ts — `SharedAudio.setIceServers` (FUNC-001) y tope de 128 en `pendingIce` (SEC-017)
- modificar cloud/guest/call.ts — cola `early` acotada a 128 por par (SEC-017), renovacion TURN periodica y en `rejoined` con `stop()` al cerrar (FUNC-001), y `diag.flush()` en `end()` (SEC-014)
- modificar web/public/vendor/components.js — exponer `releaseState(id)` y limpiar claves de `STATES` al hidratar (PERF-002)
- modificar cloud/guest/ui/room.ts — rastrear ids de `st()` y liberarlos con `releaseState` en `RoomScreen.destroy()` (PERF-002)
- modificar web/wrangler.jsonc — fijar `workers_dev: false`, `preview_urls: false` y entorno `staging` (SEC-009)
- modificar web/public/_headers — agregar HSTS y `Permissions-Policy: camera=(self)` en `/unirse.html` (SEC-015)
- modificar web/verificar.sh — actualizar validacion de `_headers` para `/unirse` y `/unirse.html`, HSTS y `wrangler.jsonc` (SEC-009, SEC-015)
- modificar docs/privacidad.md — declarar audio compartido, Google ML Kit, Firebase Crashlytics y `localStorage` en ES y EN (STORE-001)
- modificar web/public/privacidad.html — regenerar desde `docs/privacidad.md` (STORE-001)
- modificar web/public/index.html — alinear copy eliminando "Frecu Pro" y exigencia de registro (STORE-001)
- modificar web/public/landing.js — actualizar tarjeta de modo internet eliminando "Frecu Pro" y registro (STORE-001)
- modificar cloud/test/diag.test.ts — tests de gating `?diag=1` y `relayAllowed`, debounce de 2000 ms y flush en `pagehide`/`beforeunload`
- modificar cloud/test/call_turn.test.ts — tests de renovacion TURN cada 50 min, `rejoined`/`refresh`, `stop()`, `setIceServers`, tope 128 en `pendingIce`/`early` y limpieza de `STATES` en `components.js`

## Tareas

- [x] T1: Restringir `?diag=1` y `relay=1` a entornos de depuracion y aplicar debounce de 2000 ms con flush en `DiagLog`
  - files: cloud/guest/diag.ts, cloud/guest/mesh.ts, cloud/test/diag.test.ts
  - ac: AC3, AC4
  - verify: cd cloud && npm run typecheck && npx vitest run test/diag.test.ts test/relay.test.ts
- [x] T2: Acotar `pendingIce`/`early` a 128 entradas por par e implementar renovacion TURN cada 50 min y en `rejoined`
  - files: cloud/guest/mesh.ts, cloud/guest/share.ts, cloud/guest/call.ts, cloud/test/call_turn.test.ts
  - ac: AC5, AC7
  - verify: cd cloud && npm run typecheck && npx vitest run test/mesh.test.ts test/call_turn.test.ts test/share.test.ts
- [x] T3: Limpiar claves de `STATES` en `components.js` y al desmontar `RoomScreen`
  - files: web/public/vendor/components.js, cloud/guest/ui/room.ts, cloud/test/call_turn.test.ts
  - ac: AC6
  - verify: cd cloud && npm run typecheck && npm run build && npx vitest run test/call_turn.test.ts
- [x] T4: Endurecer `web/wrangler.jsonc`, `web/public/_headers` y `web/verificar.sh`
  - files: web/wrangler.jsonc, web/public/_headers, web/verificar.sh
  - ac: AC1, AC2
  - verify: node --test web/test/*.test.mjs && bash web/verificar.sh
- [x] T5: Actualizar politica de privacidad (`docs/privacidad.md` y `privacidad.html`) y copy de landing (`index.html` y `landing.js`)
  - files: docs/privacidad.md, web/public/privacidad.html, web/public/index.html, web/public/landing.js, web/verificar.sh
  - ac: AC8
  - verify: python3 web/generar_privacidad.py --comprobar && node --test web/test/*.test.mjs && bash web/verificar.sh && (cd cloud && npm run typecheck && npm test)

## Riesgos

- R1: Un fallo temporal de red al renovar TURN a los 50 min podria degradar credenciales validas a STUN-only — mitigado ignorando respuestas de renovacion que no incluyan servidores `turn:`/`turns:` cuando ya existen credenciales.
- R2: `web/public/vendor/components.js` se copia a `cloud/build/public/vendor/components.js` durante `npm run build` — mitigado verificando tanto `node --test web/test/*.test.mjs` como `cd cloud && npm test` (que ejecuta `npm run build`).

## Cierre

### Resumen

Se implementaron y verificaron todas las correcciones de auditoria asignadas al corte C6:
- `SEC-009`: `web/wrangler.jsonc` fija `"workers_dev": false`, `"preview_urls": false` y define el entorno `env.staging` (`frecu-web-staging` en `staging.frecu.app` con assets `./public`), validado con `wrangler deploy --dry-run` y `--env staging --dry-run`.
- `SEC-014`: `?diag=1` y `relay=1` quedan desactivados en produccion mediante `isDebugEnvironment` (`data-debug="1"`, `localhost`, `127.0.0.1` o `staging-*`) y `relayAllowed`; `DiagLog` agrupa escrituras en `localStorage` con debounce de 2000 ms (`DIAG_SAVE_DEBOUNCE_MS`), maneja cuotas recortando entradas antiguas hasta guardar y vuelca de inmediato en `pagehide`, `beforeunload`, `flush()` y `Call.end()`.
- `SEC-015`: `web/public/_headers` añade `Strict-Transport-Security: max-age=31536000; includeSubDomains` en `/*` y sobrescribe `Permissions-Policy: camera=(self)` tanto en `/unirse` como en `/unirse.html`.
- `SEC-017`: `Mesh.pendingIce`, `SharedAudio.pendingIce` y `Call.early` (`BoundedSignalQueue`) limitan a un maximo de 128 entradas por par (`MAX_PENDING_ICE`), descartando el exceso.
- `PERF-002`: `web/public/vendor/components.js` expone `releaseState(id)` y `releaseStates(root)` y borra entradas de `STATES` al hidratar; `RoomScreen.destroy()` llama `releaseStates(this.root)`.
- `FUNC-001`: `LazyIceServers` renueva credenciales TURN automaticamente cada 50 min (`TURN_REFRESH_MS = 3_000_000`) y bajo demanda en `Call.rejoined` (`refresh()`), propagando a `Mesh.setIceServers` y `SharedAudio.setIceServers` solo si la respuesta incluye TURN, y cancelando temporizadores en `Call.end()` (`stop()`).
- `STORE-001`: `docs/privacidad.md` (ES/EN) y la pagina regenerada `web/public/privacidad.html` declaran audio compartido (`mediaProjection` / `AudioPlaybackCapture`), Google ML Kit (`mobile_scanner`), Firebase Crashlytics en compilaciones de produccion y uso de `localStorage` en `frecu.app` y `join.frecu.app`; `web/public/index.html` y `web/public/landing.js` eliminan las referencias obsoletas a "Frecu Pro" y registro.

### Desviaciones

- En `web/public/vendor/components.js` se añadieron tanto `releaseState(id)` como `releaseStates(root)` para que `RoomScreen.destroy()` libere todas las claves de canvas dentro de su contenedor sin superar el limite de 500 lineas de codigo de `cloud/guest/ui/room.ts`.
- En `cloud/guest/diag.ts`, `DiagLog.save()` paso de un tope fijo de 5 intentos de recorte a un bucle decreciente hasta guardar o agotar entradas, corrigiendo el caso de cuota ajustada tras acumular varias lineas durante el debounce.

### Decisiones

- Se mantuvo `relayRequested(hash, search)` como funcion pura de parsing para preservar compatibilidad con `cloud/test/relay.test.ts` y se añadio `relayAllowed(hash, search, env?)` usada por `Call`.
- Al igual que en la app Flutter (`room_provider.dart`), una renovacion de TURN que falle o devuelva solo STUN no reemplaza credenciales TURN vigentes.
- `web/verificar.sh` incorpora la verificacion en Node (`node:vm`) de `STATES.size === 0` tras 10 ciclos en `components.js`, ademas de HSTS, `/unirse.html`, `wrangler.jsonc`, privacidad y landing.

### Pendientes

- Verificar HSTS en el panel de Cloudflare (SSL/TLS > Edge Certificates) al desplegar en produccion y confirmar el dominio personalizado `staging.frecu.app` al usar `--env staging`.
- Actualizar enlaces finales a App Store y Google Play en la landing (`web/public/index.html`) cuando la app este publicada.
