---
kind: standard
---

# SEO de la landing de frecu.app

## Objetivo

Antes de publicar `frecu.app`, la landing y la política quedan listas para buscadores y para compartirse: canonical, robots, Open Graph y Twitter completos con una imagen de 1200 × 630 fiel a la landing, ícono de iPhone, datos estructurados JSON-LD, `robots.txt` y `sitemap.xml`. Las métricas son las analíticas que Cloudflare ya da del lado del servidor: no se añade ningún script de analítica, cookie ni servicio externo, y la CSP no cambia. La política explica qué hace el sitio web con cada visita.

## Fuera de alcance

- Cualquier script de analítica, cookie, píxel o servicio externo; cambiar la CSP.
- El `wrangler deploy` real y dar de alta el sitio en Google Search Console u otros buscadores.
- Enlaces a la App Store o Google Play y calificaciones en el JSON-LD (aún no están publicadas).
- Revisar el resto de `docs/privacidad.md` (solo se añade la sección del sitio web).
- Tocar `cloud/`, `lib/` o `test/`.

## Supuestos

- A1: las analíticas del lado del servidor de Cloudflare (Web Analytics sin script / métricas del Worker) bastan como métricas del sitio (decidido con el usuario).
  - impacto: alto
- A2: el público es Colombia: `og:locale` es `es_CO` y el precio del JSON-LD va en COP.
- A3: Google Chrome está instalado en `/Applications/Google Chrome.app`, como para `docs/marca/generar_iconos.py`.

## Criterios de aceptación

- AC1: CUANDO se ejecuta `python3 web/generar_og.py` ENTONCES escribe `web/public/og.png` (PNG de 1200 × 630, tema de noche, fondo #060708 con la retícula de puntos, marca «frecu», kicker «Sin internet · sin cobertura», titular «Todo tu grupo en la misma frecu.» con «misma frecu.» en lima #C4E05C y un teléfono con la pantalla de la frecu, sin texto cortado) y `web/public/apple-touch-icon.png` (180 × 180, desde `docs/marca/frecu-icono-512.png`); con `--comprobar` sale con 1 si falta alguno o no tiene su tamaño.
  - test: manual
- AC2: CUANDO se lee el `<head>` de `web/public/index.html` ENTONCES tiene canonical `https://frecu.app/`, `robots` «index, follow», Open Graph completo (`og:site_name`, `og:locale` es_CO, `og:image` `https://frecu.app/og.png` con ancho, alto y alt), `twitter:card` summary_large_image con título, descripción e imagen, `apple-touch-icon`, y la meta description y la de OG no dicen «sin cuentas» y miden 155 caracteres o menos.
- AC3: CUANDO se lee `web/public/index.html` ENTONCES lleva un `<script type="application/ld+json">` con JSON válido: un `MobileApplication` (Frecu, «Android, iOS», CommunicationApplication, `inLanguage` es, oferta de precio 0 en COP, autor la persona Jorge Palacio Barcinilla, url `https://frecu.app/`) y un `WebSite`, sin calificaciones ni enlaces a tiendas.
- AC4: CUANDO se genera `web/public/privacidad.html` ENTONCES tiene canonical `https://frecu.app/privacidad` y Open Graph básico, y la política (`docs/privacidad.md`) tiene la sección «Este sitio web» / «This website»: sin cookies, sin scripts de analítica ni servicios de terceros, y Cloudflare procesa la IP y datos técnicos de cada visita para entregar la página y para estadísticas agregadas de tráfico.
- AC5: CUANDO se sirve `web/` con `npx wrangler@4.160.0 dev` ENTONCES `/robots.txt` (permite todo, con `Sitemap: https://frecu.app/sitemap.xml`) sale como `text/plain`, `/sitemap.xml` (`/` y `/privacidad`, lastmod 2026-11-11) como XML, y `/og.png` como `image/png` con caché de un día, igual que `apple-touch-icon.png`.
  - test: manual
- AC6: CUANDO se ejecuta `bash web/verificar.sh` ENTONCES acepta `<script type="application/ld+json">` pero sigue rechazando cualquier otro `<script>` sin `src`, y su bloque «SEO» falla si falta `og.png` (1200 × 630), `apple-touch-icon.png`, `robots.txt` o `sitemap.xml`, si `index.html` no tiene canonical, `og:image` o `twitter:card`, o si el JSON-LD no es JSON válido; con todo en su sitio, `bash web/verificar.sh --deploy` pasa.
- AC7: CUANDO se abre la landing servida con `wrangler dev` en Chrome sin interfaz ENTONCES no hay errores de consola ni violaciones de CSP.
  - test: manual

## Diseño

- **`web/og/og.html`.** Plantilla de 1200 × 630 que carga `../public/fuentes.css`, `../public/vendor/base.css`, `ui.css`, `screens.css`, `../public/landing.css` y los scripts `vendor/engine.js`, `components.js` y `screens.js`, con `data-theme="dark"`. A la izquierda la marca (`canvas data-c="brand"` + «frecu»), el kicker y el titular con `<em>`; a la derecha un `.lp-phone` con `phone(V.room({kind:'rx'}))` y el reparto de personas de la landing, y luego `hydrate()`. Un script propio de la plantilla (`og.js`) hace el montaje.
- **`web/generar_og.py`.** Abre la plantilla como archivo con Chrome sin interfaz (`--headless`, `--screenshot`, `--window-size=1200,630`, `--hide-scrollbars`, `--force-device-scale-factor=1`, `--virtual-time-budget` para que carguen las fuentes y corran unos cuadros), y reduce `docs/marca/frecu-icono-512.png` a 180 px con `sips`. `--comprobar` solo revisa que existan y su tamaño.
- **`web/verificar.sh`.** En «Scripts en línea» y «Páginas» se excluyen las líneas con `type="application/ld+json"`; bloque «SEO» antes de «Despliegue», con el tamaño de `og.png` leído en Python y el JSON-LD validado con `json.loads`.
- **`web/public/_headers`.** `/og.png` y `/apple-touch-icon.png` con `Cache-Control: public, max-age=86400`.

## Archivos

- crear web/generar_og.py — genera og.png con Chrome sin interfaz y apple-touch-icon.png con sips
- crear web/og/og.html — plantilla de la imagen para compartir
- crear web/og/og.js — monta el teléfono con la pantalla de la frecu en la plantilla
- crear web/public/og.png — imagen para compartir, 1200 × 630
- crear web/public/apple-touch-icon.png — ícono de iPhone, 180 × 180
- crear web/public/robots.txt — permite todo y apunta al sitemap
- crear web/public/sitemap.xml — / y /privacidad
- modificar web/public/index.html — canonical, robots, OG, Twitter, apple-touch-icon, descripciones y JSON-LD
- modificar web/generar_privacidad.py — canonical y OG básico de la política
- modificar web/public/privacidad.html — regenerada con `python3 web/generar_privacidad.py`
- modificar docs/privacidad.md — sección «Este sitio web» / «This website»
- modificar web/public/_headers — caché de un día para og.png y apple-touch-icon.png
- modificar web/verificar.sh — permitir JSON-LD en línea y bloque «SEO»
- modificar web/README.md — cómo regenerar la imagen para compartir

## Tareas

- [x] T1: Imagen para compartir e ícono de iPhone
  - files: web/generar_og.py, web/og/og.html, web/og/og.js, web/public/og.png, web/public/apple-touch-icon.png
  - ac: AC1
  - verify: python3 web/generar_og.py --comprobar
- [x] T2: Metadatos, JSON-LD, robots, sitemap y caché de la landing
  - files: web/public/index.html, web/public/robots.txt, web/public/sitemap.xml, web/public/_headers, web/verificar.sh
  - ac: AC2, AC3, AC5, AC6, AC7
  - verify: bash web/verificar.sh
- [x] T3: La política explica el sitio web y lleva su canonical
  - files: docs/privacidad.md, web/generar_privacidad.py, web/public/privacidad.html, web/README.md
  - ac: AC4, AC6
  - verify: bash web/verificar.sh --deploy

## Riesgos

- R1: la captura sale antes de que carguen las fuentes o el primer cuadro del canvas — `--virtual-time-budget` y revisar el PNG a ojo antes de darlo por bueno.
- R2: `og.png` cambia de bytes en cada ejecución — `--comprobar` solo mira existencia y tamaño, no el contenido.

## Cierre

### Resumen

`frecu.app` queda lista para buscadores y para compartirse. `web/generar_og.py` captura con Chrome sin interfaz la plantilla `web/og/og.html` (marca, kicker, «Todo tu grupo en la misma frecu.» con «misma frecu.» en lima y el teléfono con la frecu y el reparto de la landing sobre el dial) en `og.png` de 1200 × 630, revisada a ojo, y reduce el ícono a `apple-touch-icon.png` de 180 × 180. `index.html` lleva canonical, robots, Open Graph y Twitter completos, `apple-touch-icon`, descripciones sin «sin cuentas» (153 y 132 caracteres) y JSON-LD con `MobileApplication` y `WebSite`. Hay `robots.txt` y `sitemap.xml`, y `_headers` da un día de caché a las dos imágenes. La política suma «Este sitio web» / «This website» y su página lleva canonical `/privacidad` y OG básico. `verificar.sh` admite solo JSON-LD como script en línea (se vio rechazar un `<script>alert(1)</script>` y un JSON-LD roto) y suma el bloque «SEO»; `bash web/verificar.sh --deploy` pasa. Con `wrangler dev` (puerto 8811), `/robots.txt` sale `text/plain`, `/sitemap.xml` `application/xml` y `/og.png` y `/apple-touch-icon.png` `image/png` con `max-age=86400`; Chrome sin interfaz no registró errores de consola ni de CSP en `/` ni en `/privacidad`.

### Desviaciones

- La plantilla monta el teléfono en un script aparte, `web/og/og.js`, y copia el dibujante `lpdial` de `landing.js` (que no se puede cargar sin el resto de la landing).
- La meta description de `privacidad.html` también decía «sin cuentas»; pasa a «sin analítica, sin publicidad y sin grabar audio».
- `generar_og.py` sirve `web/` en 127.0.0.1 durante la captura en vez de abrir la plantilla como archivo, para que las fuentes carguen sin restricciones de `file://`.

### Decisiones

- Métricas: solo las analíticas de Cloudflare del lado del servidor; sin scripts, cookies ni servicios externos, y la CSP sin cambios.
- `generar_og.py --comprobar` solo mira existencia y tamaño de los PNG: la captura no es idéntica byte a byte.
- AC2, AC3, AC4 y AC6 se comprueban con `web/verificar.sh` y el generador (no hay suite de pruebas para `web/`); AC1, AC5 y AC7 se comprobaron a mano.
- El aviso CWE-79 de `og.js` es el mismo patrón de `landing.js`: inserta HTML estático del prototipo, sin datos de quien visita.

### Pendientes

- Desplegar con `wrangler deploy` (lo hace la sesión principal con la confirmación del usuario).
- P248: dar de alta el sitio en Google Search Console con el sitemap y probar la vista previa de `og.png`.
- P235: la política aún no menciona el registro de la función Pro.
