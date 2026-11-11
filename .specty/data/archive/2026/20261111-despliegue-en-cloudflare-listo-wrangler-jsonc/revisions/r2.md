---
kind: standard
epic: 20261111-landing-de-frecu-en-frecu-app
slice: C4
---

# Despliegue en Cloudflare listo: `wrangler.jsonc` (`frecu-web` en `frecu.app`), `_headers` con CSP y caché, README y dry-run en `verificar.sh`

## Objetivo

El sitio de `web/` queda listo para publicarse en `frecu.app` como Worker de Cloudflare de solo assets (`frecu-web`), con cabeceras de seguridad (CSP solo `'self'` para scripts, fuentes y conexiones) y caché larga para fuentes y corta para HTML, CSS y JS. `web/verificar.sh --deploy` corre además el dry-run de wrangler y `web/README.md` explica cómo previsualizar, verificar y desplegar.

## Fuera de alcance

- El `wrangler deploy` real: lo hace la sesión principal con la confirmación del usuario.
- `account_id` en `wrangler.jsonc` y cualquier configuración de la zona `frecu.app` en Cloudflare.
- Un `package.json` en `web/`: wrangler se usa con `npx` en la versión 4.160.0 de `cloud/`.
- Tocar `cloud/`, `lib/`, `test/`, `docs/` o las páginas de `web/public` (salvo crear `_headers`).
- Tocar los bloques de `web/verificar.sh` anteriores a «Despliegue».

## Supuestos

- A1: El dominio `frecu.app` está en la misma cuenta de Cloudflare que hará el despliegue y su apex no tiene otro registro que choque con el dominio personalizado.
  - impacto: alto
- A2: En wrangler 4 el valor por defecto de `assets.html_handling` es `auto-trailing-slash`, que sirve `/privacidad` desde `privacidad.html`; por eso no se declara.
- A3: `wrangler dev` aplica `_headers` y `not_found_handling` igual que el despliegue, así que lo que se comprueba en local vale para `frecu.app`.
- A4: `wrangler deploy --dry-run` no necesita sesión de Cloudflare ni `account_id`.

## Criterios de aceptación

- AC5: CUANDO se ejecuta `npx wrangler deploy --dry-run` dentro de `web/` (o `bash web/verificar.sh --deploy`) ENTONCES pasa con el Worker `frecu-web`, assets de `./public`, `not_found_handling: 404-page` y la ruta `frecu.app` como dominio personalizado; y `verificar.sh --deploy` sale con 1 si el dry-run falla.
- AC6: CUANDO el sitio responde (con `wrangler dev`) ENTONCES `/`, `/privacidad` y los CSS y JS llevan la CSP (`default-src 'self'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data:; font-src 'self'; connect-src 'self'; frame-ancestors 'none'; base-uri 'self'; form-action 'none'`), `X-Content-Type-Options: nosniff`, `Referrer-Policy: strict-origin-when-cross-origin`, `Permissions-Policy` que niega cámara, micrófono, geolocalización e interest-cohort, y `X-Frame-Options: DENY`, con `Cache-Control` corto (`public, max-age=300, must-revalidate`); `/fonts/…` lleva `public, max-age=31536000, immutable`; `/no-existe` responde 404 con `404.html`; y Chrome no registra violaciones de CSP al abrir `/`, `/privacidad` y `/no-existe`.
  - test: manual

## Diseño

- **`web/wrangler.jsonc`.** `name: "frecu-web"`, sin `main`, `compatibility_date: "2026-11-01"` (la de `cloud/`), `assets: { directory: "./public", not_found_handling: "404-page" }`, `routes: [{ pattern: "frecu.app", custom_domain: true }]`. Sin `account_id`.
- **`web/public/_headers`.** Bloque `/*` con la CSP y las demás cabeceras de seguridad y la caché corta; bloque `/fonts/*` que quita el `Cache-Control` heredado (`! Cache-Control`) y pone la caché larga e inmutable.
- **`web/verificar.sh`.** Bloque nuevo «Despliegue» al final, antes del resumen: existen `wrangler.jsonc` y `public/_headers`, `wrangler.jsonc` nombra `frecu-web` y `frecu.app`, y `_headers` lleva `script-src 'self'`, `frame-ancestors 'none'` e `immutable`. Con `--deploy` corre además `npx -y wrangler@4.160.0 deploy --dry-run` dentro de `web/` (se puede cambiar con la variable `WRANGLER`) y falla si falla.
- **`web/README.md`.** Breve, en español: qué es, previsualizar, regenerar la privacidad, verificar y desplegar.

## Archivos

- crear web/wrangler.jsonc — Worker de solo assets `frecu-web` en `frecu.app`
- crear web/public/_headers — CSP, cabeceras de seguridad y caché
- modificar web/verificar.sh — bloque «Despliegue» y opción `--deploy`
- crear web/README.md — cómo previsualizar, verificar y desplegar

## Tareas

- [x] T1: `wrangler.jsonc` de solo assets en `frecu.app`
  - files: web/wrangler.jsonc
  - ac: AC5
  - verify: cd web && npx -y wrangler@4.160.0 deploy --dry-run
- [x] T2: `_headers` con CSP, cabeceras de seguridad y caché
  - files: web/public/_headers
  - ac: AC6
  - verify: bash web/verificar.sh
- [x] T3: Bloque «Despliegue» y `--deploy` en `verificar.sh`
  - files: web/verificar.sh
  - ac: AC5, AC6
  - verify: bash web/verificar.sh --deploy
- [x] T4: `web/README.md`
  - files: web/README.md
  - ac: AC5
  - verify: bash web/verificar.sh

## Riesgos

- R1: La CSP podría bloquear algo del motor (canvas, `data:` del grano de `base.css`, estilos `style=`) — `img-src` permite `data:`, `style-src` permite `'unsafe-inline'` y se revisa la consola de Chrome con `wrangler dev`.
- R2: Con fuentes inmutables, cambiar un woff2 sin cambiar su nombre deja la versión vieja en caché un año — el README lo advierte: renombrar el archivo al cambiarlo.

## Cierre

### Resumen

`web/wrangler.jsonc` define el Worker de solo assets `frecu-web` (`compatibility_date` 2026-11-01, `./public`, `not_found_handling: 404-page`, dominio personalizado `frecu.app`, sin `account_id`); `wrangler deploy --dry-run` con wrangler 4.160.0 pasa. `web/public/_headers` pone en todo el sitio la CSP, `nosniff`, `Referrer-Policy`, `Permissions-Policy`, `X-Frame-Options: DENY` y caché de 300 s, y en `/fonts/*` un año inmutable. `web/verificar.sh` suma el bloque «Despliegue» y la opción `--deploy` (sale con 1 si el dry-run falla). `web/README.md` explica previsualizar, regenerar la privacidad, verificar y desplegar. Comprobado con `wrangler dev` y curl: cabeceras en `/`, `/privacidad`, CSS, JS y `/fonts/archivo/Archivo.woff2`; `/privacidad.html` redirige a `/privacidad`; `/no-existe` da 404 con `404.html`; `/_headers` no se publica. Chrome sin interfaz no registra violaciones de CSP en `/`, `/privacidad` ni `/no-existe` (un control con violación sí se registra) y la landing se pinta con sus scripts.

### Desviaciones

- El README y `verificar.sh` usan `npx wrangler@4.160.0` (fijada, la de `cloud/`) en vez de `npx wrangler` a secas, porque `web/` no tiene `package.json`.

### Decisiones

- `html_handling` no se declara: su valor por defecto (`auto-trailing-slash`) sirve `/privacidad` desde `privacidad.html` y redirige `/privacidad.html` a `/privacidad`.
- `/fonts/*` quita con `! Cache-Control` la caché corta heredada de `/*` antes de poner la larga, para no mandar dos valores.
- `verificar.sh --deploy` admite la variable `WRANGLER` para usar otro binario (p. ej. el de `cloud/node_modules/.bin/wrangler`).

### Pendientes

- Desplegar `frecu-web` (`cd web && npx wrangler@4.160.0 deploy`) con la sesión de Cloudflare en la cuenta de `frecu.app` y confirmar el dominio personalizado y las cabeceras en producción; lo decide la persona.
- AC5 no tiene una prueba con su id: lo cubre el bloque «Despliegue» de `web/verificar.sh --deploy`.
