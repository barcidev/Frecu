---
kind: epic
---

# Landing de Frecu en frecu.app

## Objetivo

Frecu tiene una página pública en `frecu.app`, fiel al sistema de diseño Portadora: pinta pantallas reales de la app con el motor del prototipo y enlaza la política de privacidad. Prototipo aprobado: `docs/diseno/landing/` (en la carpeta principal, sin commit). El sitio queda listo para desplegarse como Worker de Cloudflare con assets estáticos, sin servicios de terceros.

## Fuera de alcance

- Desplegar (`wrangler deploy` real): lo hace la sesión principal con la confirmación del usuario.
- Llenar los datos entre corchetes de la política de privacidad (fecha, responsable, correo) y el correo del enlace «Contacto» del pie: quedan como marcadores.
- Rediseñar la landing o cambiar el prototipo de `docs/diseno/`.
- Tocar el Worker `cloud/` (`frecu-cloud`), `lib/` o las pruebas de Flutter.
- Enlaces a las tiendas: siguen como «Muy pronto».

## Supuestos

- A1: El dominio `frecu.app` está en la misma cuenta de Cloudflare donde se desplegará el Worker, y la zona no tiene otro registro en el apex que choque con el dominio personalizado.
  - impacto: alto
- A2: Las fuentes de `assets/fonts/` (Archivo, Martian Mono y Doto, variables, OFL) son las mismas familias y ejes que el prototipo pedía a Google Fonts; servirlas desde el sitio no cambia el aspecto.
- A3: Los seis archivos del prototipo se copian desde la carpeta principal, que tiene los cambios aprobados de `.note-chip` y `.geo-tag` aún sin commit; la copia en `web/public/vendor/` es independiente de `docs/`.
- A4: Las pantallas del prototipo usan atributos `style` (variables como `--s`), así que la CSP permite estilos en línea, pero no scripts en línea.

## Criterios de aceptación

- AC1: CUANDO se abre `web/public/index.html` servido por `wrangler dev` ENTONCES se ve la landing del prototipo (héroe con el teléfono animado, pasos, la nota, funciones con «Pro», privacidad y cierre), con el reparto Jorge, Yiris, Leo, Milagros, Aldair y Sandra y el cambio de tema de noche y de día.
  - test: manual
- AC2: CUANDO se carga cualquier página de `web/public` ENTONCES no se pide nada fuera del propio sitio: ni Google Fonts ni rutas `../prototipo`; Archivo, Martian Mono y Doto salen de `fonts/` con su licencia OFL al lado, y Archivo conserva su eje de ancho (`font-stretch: 125%`).
- AC3: CUANDO se ejecuta `python3 web/generar_privacidad.py` ENTONCES se reescribe `web/public/privacidad.html` desde `docs/privacidad.md`, con el estilo de la landing, sin las notas «>» y con los datos entre corchetes resaltados.
- AC4: CUANDO se pide una ruta que no existe ENTONCES el sitio responde 404 con `404.html`, del mismo estilo y con enlace al inicio.
- AC5: CUANDO se ejecuta `npx wrangler deploy --dry-run` dentro de `web/` ENTONCES pasa con el Worker `frecu-web`, assets de `./public` y la ruta `frecu.app` como dominio personalizado.
- AC6: CUANDO el sitio responde ENTONCES lleva cabeceras de seguridad (CSP solo `'self'` para scripts, fuentes y conexiones; `X-Content-Type-Options`, `Referrer-Policy`, `Permissions-Policy`, marco prohibido) y caché larga para fuentes y corta para HTML, CSS y JS.

## Diseño

- **Estructura.** `web/` en la raíz, sin depender de `docs/` al servir. `web/public/` es lo publicado: `index.html`, `privacidad.html`, `404.html`, `landing.css`, `landing.js`, `tema.js`, `fuentes.css`, `favicon.svg`, `_headers`, `vendor/` (base.css, ui.css, screens.css, engine.js, components.js, screens.js copiados del prototipo) y `fonts/`.
- **Sin scripts en línea.** El script del tema que estaba en `<head>` pasa a `tema.js` (cargado sin `defer` para no parpadear); así la CSP no necesita `'unsafe-inline'` en `script-src`.
- **Fuentes propias.** `fuentes.css` declara `@font-face` para Archivo (peso 100–900, ancho 62–125 %), Martian Mono (peso 100–800, ancho 75–112.5 %) y Doto (peso 100–900) con `font-display: swap`. Se convierten a woff2 con fonttools y brotli si están disponibles; si no, se sirven en ttf.
- **Privacidad.** `web/generar_privacidad.py` adapta el generador del prototipo: lee `docs/privacidad.md` y escribe `web/public/privacidad.html` con `fuentes.css`, `vendor/base.css`, `landing.css` y `tema.js`.
- **Cloudflare.** `web/wrangler.jsonc`: Worker de solo assets `frecu-web`, `assets.directory: ./public`, `not_found_handling: 404-page`, `routes: [{ pattern: "frecu.app", custom_domain: true }]`. `_headers` con la CSP y la caché.
- **Verificación.** `web/verificar.sh` comprueba los archivos, que nada en `web/public` apunte a Google Fonts ni a `../prototipo`, que no haya scripts en línea y que Archivo tenga eje `wdth`; con `--deploy` corre además el dry-run de wrangler.

## Cortes

- C1: Sitio base en web/public: landing del prototipo con rutas a `vendor/` (copias de los seis archivos de Portadora), favicon, tema en `tema.js` sin scripts en línea y `web/verificar.sh`
  - ac: AC1
- C2: Fuentes propias: Archivo, Martian Mono y Doto en woff2 con su OFL, `fuentes.css` y sin Google Fonts
  - ac: AC2
  - depends: C1
- C3: Política de privacidad generada desde `docs/privacidad.md` y página 404 con el estilo de la landing
  - ac: AC3, AC4
  - depends: C1
- C4: Despliegue en Cloudflare listo: `wrangler.jsonc` (`frecu-web` en `frecu.app`), `_headers` con CSP y caché, README y dry-run en `verificar.sh`
  - ac: AC5, AC6
  - depends: C2, C3

## Riesgos

- R1: Las fuentes variables completas pesan (≈1,2 MB en ttf) — se sirven en woff2 si hay fonttools, con caché larga e inmutable.
- R2: La CSP podría bloquear algo del motor (canvas, `data:` del grano en `base.css`) — `img-src` permite `data:` y se revisa la consola con `wrangler dev`.
- R3: El dry-run de wrangler necesita descargarlo con `npx` — se usa la versión 4.160.0, la misma de `cloud/`.

## Cierre

### Resumen

- La landing de Frecu está en `web/`, lista para Cloudflare. Es un Worker de solo assets, `frecu-web`, con dominio personalizado en `frecu.app`.
- Es fiel al prototipo aprobado: pinta pantallas reales de la app con el motor de Portadora, copiado en `web/public/vendor/`. El reparto es Jorge, Yiris, Leo, Milagros, Aldair y Sandra, y la función por internet aparece como Pro con registro.
- Sirve sus propias fuentes en woff2 con su OFL, sin Google Fonts. No tiene scripts en línea y lleva una CSP estricta en `_headers`.
- Incluye la política de privacidad generada desde `docs/privacidad.md` y una página 404.
- `web/verificar.sh --deploy` comprueba todo y corre el dry-run de wrangler. Además se revisó con `wrangler dev` en el navegador: no hubo errores de consola ni violaciones de CSP, y `/no-existe` responde 404.

### Desviaciones

- Al proponerla como un solo cambio era demasiado grande (24 archivos), así que se convirtió en épica de 4 cortes.
- `engine.js` (616 líneas) superaba `max-lines`. El usuario eligió excluir `web/public/vendor/**`, pero Specty no deja editar la configuración a un agente: queda pendiente P223.
- wrangler se invoca como `npx wrangler@4.160.0` porque `web/` no tiene package.json.

### Decisiones

- `vendor/` son copias literales del prototipo. Si el prototipo cambia, hay que volver a copiarlas.
- Las fuentes y los recursos se sirven desde el propio sitio, por coherencia con «sin rastreo».

### Pendientes

- Desplegar con `cd web && npx wrangler@4.160.0 deploy` (P233). El usuario pidió esperar a tener su nombre y su correo para la política (P230).
- `docs/privacidad.md` aún no menciona el registro de la función Pro por internet.
- El kicker de privacidad y de la 404 sale sin su trazo lima, porque esas páginas no cargan `vendor/screens.css`.
