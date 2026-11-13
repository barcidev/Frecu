---
kind: standard
---

# Invitado web en join.frecu.app

## Objetivo

La página del invitado web (Worker `frecu-cloud` de `cloud/`) pasa a servirse en el subdominio `join.frecu.app` en lugar de `unirse.frecu.app`, como pidió el usuario. La landing de frecu.app sigue recibiendo al invitado en `/unirse` y ahora lo lleva a `https://join.frecu.app/j/<id>#…`.

## Fuera de alcance

- El `wrangler deploy` real de `cloud/` y de `web/` (lo hace la sesión principal con la confirmación del usuario).
- Código Dart: la URL de la app sigue llegando por `--dart-define=FRECU_CLOUD_URL`.
- La ruta de la landing: sigue siendo `/unirse`.
- El corte C7 pendiente de la épica `20261111-invitado-web`.
- Los archivos de `web/public/vendor/`.

## Supuestos

- A1: La zona `frecu.app` está en la misma cuenta de Cloudflare que el Worker `frecu-cloud`, así que `custom_domain = true` crea el DNS y el certificado de `join.frecu.app` al desplegar.
  - impacto: alto
- A2: El Worker sigue sirviéndose también en workers.dev para las versiones de la app compiladas con esa URL.
- A3: `unirse.frecu.app` nunca se publicó, así que no hace falta redirigirlo.

## Criterios de aceptación

- AC1: CUANDO la landing valida un enlace de invitación de cualquier host (workers.dev, frecu.app, join.frecu.app) ENTONCES el destino es `https://join.frecu.app/j/<id>#<fragmento>` (`UNIRSE_BASE`).
- AC2: CUANDO se abre `/unirse` ENTONCES el campo del enlace muestra el ejemplo `https://join.frecu.app/j/…`.
- AC3: CUANDO se busca `unirse.frecu.app` en `web/` (salvo `web/public/vendor/`), `cloud/` y `docs/` ENTONCES no aparece.
- AC4: CUANDO se ejecuta `npx wrangler deploy --dry-run` en `cloud/` ENTONCES pasa con `join.frecu.app` como dominio personalizado (`routes` en el nivel raíz de `wrangler.toml`).
  - test: manual
- AC5: CUANDO se lee `cloud/README.md` ENTONCES explica que el Worker se sirve en `https://join.frecu.app` (y sigue en workers.dev para las versiones viejas) y que la app se compila con `--dart-define=FRECU_CLOUD_URL=https://join.frecu.app`.
  - test: manual

## Archivos

- modificar web/public/unirse.js — `UNIRSE_BASE = 'https://join.frecu.app'`.
- modificar web/public/unirse.html — placeholder del campo con join.frecu.app.
- modificar web/test/unirse.test.mjs — las pruebas nombran join.frecu.app en lugar de unirse.frecu.app.
- modificar web/README.md — el host del invitado es join.frecu.app.
- modificar cloud/wrangler.toml — dominio personalizado `join.frecu.app` en `routes`, en el nivel raíz.
- modificar cloud/README.md — dominio join.frecu.app, workers.dev para versiones viejas y `FRECU_CLOUD_URL=https://join.frecu.app`.
- modificar docs/protocolo.md — URL de producción del modo internet en el ejemplo de `FRECU_CLOUD_URL`.

## Tareas

- [x] T1: La landing lleva al invitado a join.frecu.app
  - files: web/public/unirse.js, web/public/unirse.html, web/test/unirse.test.mjs, web/README.md
  - ac: AC1, AC2, AC3
  - verify: bash web/verificar.sh
- [x] T2: El Worker frecu-cloud se sirve en join.frecu.app
  - files: cloud/wrangler.toml, cloud/README.md, docs/protocolo.md
  - ac: AC3, AC4, AC5
  - verify: cd cloud && npm test

## Riesgos

- R1: Si la zona frecu.app no está en la cuenta del Worker, el deploy real falla al crear el dominio — se ve en el deploy de la sesión principal y no rompe workers.dev.

## Cierre

### Resumen

La landing (`/unirse`) lleva al invitado web a `https://join.frecu.app/j/<id>#…` (`UNIRSE_BASE` y el ejemplo del campo), y el Worker `frecu-cloud` declara `join.frecu.app` como dominio personalizado en `cloud/wrangler.toml` (`routes` en la raíz). `cloud/README.md` y `docs/protocolo.md` indican compilar la app con `FRECU_CLOUD_URL=https://join.frecu.app` y que el Worker sigue en workers.dev para las versiones anteriores. Verificado: `bash web/verificar.sh --deploy` (25 pruebas de node y dry-run de frecu-web), `npx wrangler deploy --dry-run` en `cloud/` sin avisos (wrangler lee `routes` como `[{pattern: "join.frecu.app", custom_domain: true}]`) y `npm test` de `cloud/`.

### Desviaciones

- La prueba de la base de `web/test/unirse.test.mjs` lleva ahora el id `AC1:`; las demás conservan los ids `AC4`/`AC5` de la épica original y solo cambian de host.

### Decisiones

- No se redirige `unirse.frecu.app`: nunca se publicó.
- No se cambió código Dart ni `PRODUCT.md` (no muestra la URL).

### Pendientes

- Desplegar de verdad `cloud/` (crea `join.frecu.app`) y `web/` con la confirmación del usuario, y comprobar que `https://join.frecu.app/j/<id>` responde.
- Compilar la app con `--dart-define=FRECU_CLOUD_URL=https://join.frecu.app`.
