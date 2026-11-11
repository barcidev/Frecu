---
kind: standard
epic: 20261111-landing-de-frecu-en-frecu-app
slice: C1
---

# Sitio base en web/public: landing del prototipo con rutas a `vendor/` (copias de los seis archivos de Portadora), favicon, tema en `tema.js` sin scripts en línea y `web/verificar.sh`

## Objetivo

El sitio público de Frecu nace en `web/public/` como copia fiel del prototipo aprobado de la landing (`docs/diseno/landing/`), sin depender de `docs/` al servirse: el motor y las pantallas de Portadora van copiados en `web/public/vendor/` y el script del tema sale a `tema.js`, así que no queda ningún script en línea. `web/verificar.sh` comprueba el sitio y queda listo para que los cortes siguientes le añadan comprobaciones.

## Fuera de alcance

- Fuentes propias: la página sigue pidiendo Archivo, Martian Mono y Doto a Google Fonts como el prototipo (C2).
- Política de privacidad y página 404 (C3).
- `wrangler.jsonc`, `_headers` y despliegue en Cloudflare (C4).
- Cambiar el diseño, los textos, el reparto (Jorge, Yiris, Leo, Milagros, Aldair y Sandra) o el sello «Pro» de `landing.js`.
- Tocar `docs/`, `cloud/`, `lib/` o `test/`.

## Supuestos

- A1: El prototipo aprobado (`index.html`, `landing.css`, `landing.js`, `favicon.svg`) y los seis archivos de `docs/diseno/prototipo/` se copian desde la carpeta principal, que tiene los cambios aprobados de `screens.js` y `screens.css` sin commit.
- A2: Solo `index.html` referencia `../prototipo/`; `landing.css`, `landing.js` y `favicon.svg` se copian sin cambios.
- A3: Cargar `tema.js` sin `defer` en `<head>`, antes de las hojas de estilo, fija `data-theme` antes del primer pintado igual que el script en línea, sin parpadeo.

## Criterios de aceptación

- AC1: CUANDO se abre `web/public/index.html` servido por HTTP ENTONCES se ve la landing del prototipo (héroe con el teléfono animado, pasos, la nota, funciones con «Pro», privacidad y cierre), con el reparto Jorge, Yiris, Leo, Milagros, Aldair y Sandra y el cambio de tema de noche y de día.
  - test: manual

## Diseño

- `web/public/index.html` es el `index.html` del prototipo con `../prototipo/` cambiado por `vendor/` y el `<script>` en línea del tema reemplazado por `<script src="tema.js"></script>` (sin `defer`), colocado antes de los `<link rel="stylesheet">`.
- `web/public/tema.js` contiene el mismo código del tema: lo elegido en `localStorage` (`frecu-tema`) o, si no, el del sistema.
- `web/public/vendor/` tiene copias independientes de `base.css`, `ui.css`, `screens.css`, `engine.js`, `components.js` y `screens.js`.
- `web/verificar.sh` (bash, `set -u`) acumula fallos con una función `falla` y sale con 1 si hubo alguno. Cada comprobación es una función (`comprobar_archivos`, `comprobar_sin_prototipo`, `comprobar_sin_scripts_en_linea`) llamada desde el final del script; la lista de archivos está en un arreglo, para que C2–C4 añadan archivos y funciones.

## Archivos

- crear web/public/index.html — landing del prototipo con rutas a `vendor/` y el tema en `tema.js`
- crear web/public/landing.css — estilos de la landing, copia del prototipo
- crear web/public/landing.js — escenas de la landing, copia del prototipo
- crear web/public/favicon.svg — favicon, copia del prototipo
- crear web/public/tema.js — tema de noche o de día antes del primer pintado, sin script en línea
- crear web/public/vendor/base.css — copia de Portadora
- crear web/public/vendor/ui.css — copia de Portadora
- crear web/public/vendor/screens.css — copia de Portadora
- crear web/public/vendor/engine.js — copia de Portadora
- crear web/public/vendor/components.js — copia de Portadora
- crear web/public/vendor/screens.js — copia de Portadora
- crear web/verificar.sh — comprobaciones del sitio, ampliable por los cortes siguientes

## Tareas

- [x] T1: Copiar el prototipo y Portadora a `web/public` con rutas a `vendor/` y el tema en `tema.js`
  - files: web/public/index.html, web/public/landing.css, web/public/landing.js, web/public/favicon.svg, web/public/tema.js, web/public/vendor/base.css, web/public/vendor/ui.css, web/public/vendor/screens.css, web/public/vendor/engine.js, web/public/vendor/components.js, web/public/vendor/screens.js
  - ac: AC1
  - verify: test -f web/public/index.html && test -f web/public/tema.js && ! grep -rq '\.\./prototipo' web/public
- [x] T2: `web/verificar.sh` comprueba archivos, rutas a `../prototipo` y scripts en línea
  - files: web/verificar.sh
  - ac: AC1
  - verify: bash web/verificar.sh

## Riesgos

- R1: Una ruta olvidada a `../prototipo/` rompería estilos o el motor al servir `web/public` sola — `verificar.sh` lo busca en todo `web/public` y AC1 se revisa con un servidor HTTP sobre esa carpeta.

## Cierre

### Resumen

- La landing aprobada está en `web/public/`: `index.html`, `landing.css`, `landing.js` y `favicon.svg`, copiados del prototipo de `docs/diseno/landing/`.
- Los seis archivos de Portadora están copiados en `web/public/vendor/`: base.css, ui.css, screens.css, engine.js, components.js y screens.js. Son la versión con la tarjeta de la nota en la malla (`.note-chip`) y la ubicación arriba a la izquierda (`.geo-tag`).
- El tema guardado o el del sistema se aplica desde `tema.js`, antes de pintar y sin scripts en línea.
- `web/verificar.sh` comprueba:
  - los archivos;
  - que nada apunte a `../prototipo`;
  - que no haya scripts ni manejadores en línea.
- AC1 se revisó a mano en Chrome, servido por HTTP: 11 peticiones con 200 y sin errores en consola. Se vieron el héroe animado, los pasos, la nota, las funciones con «Pro», la privacidad, el reparto Jorge, Yiris, Leo, Milagros, Aldair y Sandra, y el cambio de tema.

### Desviaciones

- `web/public/vendor/engine.js` (616 líneas) superaba el límite de 500 de `max-lines`. Por decisión del usuario, `.specty/data/config.yaml` excluye `web/public/vendor/**` con `lines.exclude`.

### Decisiones

- Las copias de `vendor/` son literales: no se dividen ni se reformatean, para poder compararlas con el prototipo.
- En C1 las fuentes siguen saliendo de Google Fonts. C2 las cambia por fuentes propias.
- Los avisos CWE-79 de `landing.js` (`innerHTML` en las líneas 34, 126 y 132) no aplican. Esas líneas solo insertan plantillas fijas del prototipo y datos calculados en la página, como la hora o la nota. No hay entrada de la persona ni datos de la URL.

### Pendientes

- C2: fuentes propias. C3: privacidad y 404. C4: Cloudflare y despliegue.
