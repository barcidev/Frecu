---
kind: standard
epic: 20261111-landing-de-frecu-en-frecu-app
slice: C3
---

# Política de privacidad generada desde `docs/privacidad.md` y página 404 con el estilo de la landing

## Objetivo

`frecu.app` publica la política de privacidad como `privacidad.html`, generada desde `docs/privacidad.md` con el estilo de la landing, y tiene una página 404 propia con la misma cabecera y pie y un enlace al inicio. `web/verificar.sh` comprueba que ambas existen, que la política está al día con el Markdown y que no llevan scripts en línea.

## Fuera de alcance

- Llenar los datos entre corchetes de la política (fecha, responsable, correo): siguen como marcadores resaltados.
- Crear `fuentes.css` (lo hace C2); este corte solo lo enlaza.
- `wrangler.jsonc` con `not_found_handling: 404-page`, `_headers` y el despliegue (C4).
- Cambiar `docs/privacidad.md`, `docs/diseno/`, `cloud/`, `lib/` o `test/`.
- Tocar los bloques de `web/verificar.sh` que no son «Páginas».

## Supuestos

- A1: `docs/privacidad.md` tiene la versión en español, una línea `---` y la versión en inglés, como espera el generador del prototipo.
  - impacto: alto
- A2: Cloudflare sirve `404.html` en cualquier ruta inexistente gracias a `not_found_handling: 404-page`, que añade C4; por eso la 404 usa rutas absolutas (`/landing.css`, `/vendor/base.css`, `/fuentes.css`, `/tema.js`, `/favicon.svg`).
- A3: Mientras C2 no se fusione, `fuentes.css` da 404 y las letras caen en la fuente del sistema; es lo esperado en este corte.

## Criterios de aceptación

- AC3: CUANDO se ejecuta `python3 web/generar_privacidad.py` ENTONCES se reescribe `web/public/privacidad.html` desde `docs/privacidad.md`, con el estilo de la landing (`fuentes.css`, `vendor/base.css`, `landing.css` y `tema.js`, sin Google Fonts ni scripts en línea), sin las notas «>» y con los datos entre corchetes resaltados con `.todo`; y `python3 web/generar_privacidad.py --comprobar` sale con 1 si el archivo registrado no coincide con lo que generaría.
- AC4: CUANDO se abre `web/public/404.html` (en cualquier ruta) ENTONCES se ve una página del mismo estilo, con la cabecera y el pie de la privacidad, un kicker, un titular corto, una línea de texto y un enlace al inicio, en tema de noche y de día y a 375 px sin desbordes.
  - test: manual

## Diseño

- **Generador.** `web/generar_privacidad.py` adapta `docs/diseno/landing/generar_privacidad.py`: misma conversión de Markdown (títulos, párrafos, listas, tablas, negritas, código; citas «>» fuera; `[dato]` → `<span class="todo">`), raíz en `parents[1]` y destino `web/public/privacidad.html`. La plantilla enlaza `fuentes.css` antes de `vendor/base.css` y `landing.css`, carga `<script src="tema.js"></script>` en `<head>` como `index.html` y quita Google Fonts y el script en línea. Con `--comprobar` no escribe: compara y sale con 1 si difiere.
- **404.** HTML a mano con la cabecera (`lp-top scrolled`, marca con `favicon.svg`) y el pie de la privacidad, `main.lp-prose` con kicker «404», titular «Fuera de rango.», una línea y un enlace a `/`. Rutas absolutas.
- **Verificación.** Bloque «Páginas» al final de `web/verificar.sh` (antes del resumen): existen las dos páginas, `generar_privacidad.py --comprobar` pasa y ninguna tiene `<script>` sin `src`.

## Archivos

- crear web/generar_privacidad.py — genera la política desde `docs/privacidad.md`
- crear web/public/privacidad.html — la política generada y registrada
- crear web/public/404.html — página de ruta inexistente con el estilo de la landing
- modificar web/verificar.sh — bloque «Páginas»

## Tareas

- [x] T1: Generador de la política y `privacidad.html` generado
  - files: web/generar_privacidad.py, web/public/privacidad.html
  - ac: AC3
  - verify: python3 web/generar_privacidad.py --comprobar && bash web/verificar.sh
- [x] T2: Página 404 con el estilo de la landing
  - files: web/public/404.html
  - ac: AC4
  - verify: bash web/verificar.sh
- [x] T3: Bloque «Páginas» en `web/verificar.sh`
  - files: web/verificar.sh
  - ac: AC3, AC4
  - verify: bash web/verificar.sh

## Riesgos

- R1: Si alguien edita `docs/privacidad.md` y no regenera, la página publicada queda vieja — `verificar.sh` falla hasta que se regenere.

## Cierre

### Resumen

`web/generar_privacidad.py` genera `web/public/privacidad.html` desde `docs/privacidad.md` con `fuentes.css`, `vendor/base.css`, `landing.css` y `tema.js` (sin Google Fonts ni scripts en línea), sin las notas «>» y con los datos entre corchetes en `.todo`; con `--comprobar` dice si el archivo registrado está al día. `web/public/404.html` lleva la cabecera y el pie de la privacidad, el kicker «Error 404», «Fuera de rango.», una línea y un enlace a `/`, con rutas absolutas. `web/verificar.sh` suma el bloque «Páginas». Revisado en Chrome en noche, día y 375 px: sin desbordes de página (la tabla de la política se desplaza dentro de sí), y solo falla `fuentes.css`, que llega con C2.

### Desviaciones

- Ninguna respecto al plan.

### Decisiones

- `verificar.sh` comprueba la privacidad con `--comprobar` en vez de regenerarla, para no reescribir archivos al verificar.
- La cabecera de la 404 lleva «Inicio» donde la privacidad lleva «English».
- Como en el prototipo, la privacidad y la 404 no cargan `vendor/screens.css`, así que el kicker sale sin su trazo lima; se ve como etiqueta.

### Pendientes

- Llenar los datos entre corchetes de `docs/privacidad.md` (fecha, responsable, correo) y regenerar con `python3 web/generar_privacidad.py`.
- AC3 no tiene una prueba con su id: lo cubre el bloque «Páginas» de `web/verificar.sh`.
