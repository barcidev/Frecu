---
kind: standard
---

# Landing: referencia a Palyris

## Objetivo

El sitio de frecu.app dice que Frecu es un producto de Palyris (https://palyris.com/), la empresa del usuario que agrupa sus apps. El pie de las cuatro páginas lo nombra con un enlace, y los datos estructurados de la landing declaran a Palyris como publicador.

## Fuera de alcance

- El cuerpo de la política de privacidad (`docs/privacidad.md`): el responsable legal sigue siendo el mismo.
- El `author` del JSON-LD, que sigue siendo la persona.
- La imagen para compartir (`og.png`), los textos del héroe y de las secciones, y los prototipos de `docs/diseno/landing/`.
- El despliegue con wrangler.

## Supuestos

- A1: Palyris es la empresa del usuario que agrupa varias apps; el usuario sigue operando como persona natural en Colombia, así que el pie nombra a Palyris sin cambiar a quién responde la política (decidido con el usuario).
  - impacto: alto
- A2: el pie es solo en español en las cuatro páginas («Hecho en Colombia»); la landing no tiene i18n propio y la parte en inglés de la política vive en su cuerpo, no en el pie, así que no hace falta un «A Palyris product».
- A3: el enlace abre palyris.com en la misma pestaña, como los demás enlaces del pie; la CSP no limita la navegación, así que `_headers` no cambia.

## Criterios de aceptación

- AC1: CUANDO se abre cualquiera de `web/public/index.html`, `unirse.html`, `404.html` o `privacidad.html` ENTONCES su pie dice «Hecho en Colombia · Un producto de Palyris · © 2026 Frecu», con «Palyris» como enlace a `https://palyris.com/`.
- AC2: CUANDO se genera `web/public/privacidad.html` con `python3 web/generar_privacidad.py` ENTONCES el pie con Palyris sale del generador, `--comprobar` pasa y el cuerpo de la política no cambia.
- AC3: CUANDO se lee el JSON-LD de `web/public/index.html` ENTONCES `MobileApplication` y `WebSite` llevan `"publisher": {"@type": "Organization", "name": "Palyris", "url": "https://palyris.com/"}`, y `author` sigue siendo la persona Jorge Palacio Barcinilla.
- AC4: CUANDO se ejecuta `bash web/verificar.sh` ENTONCES su bloque «Marca» falla si alguna de las cuatro páginas no enlaza `https://palyris.com/` en el pie o si el JSON-LD no tiene a Palyris como `publisher` de las dos entradas; con todo en su sitio pasa, igual que `node --test web/test/*.test.mjs`.
- AC5: CUANDO se mira el pie en tema claro y oscuro, en escritorio y a 375 px de ancho ENTONCES «Palyris» se distingue como enlace (color del texto principal y subrayado lima, como los enlaces de `.lp-fine`), cambia al pasar el puntero, muestra el anillo de foco con teclado y la línea no desborda ni se corta.
  - test: manual

## Diseño

- **Pie.** La línea `<span class="t-label-s c3">` pasa a `Hecho en Colombia · Un producto de <a href="https://palyris.com/">Palyris</a> · © 2026 Frecu` en `index.html`, `unirse.html`, `404.html` y en la plantilla de `generar_privacidad.py` (de la que se regenera `privacidad.html`).
- **`landing.css`.** Regla `.lp-foot-in > span a` junto a las del pie: `color: var(--tx-2)`, subrayado con `var(--signal)` (el mismo patrón que `.lp-fine a`, ajustado al tamaño de `.t-label-s`) y `:hover` a `var(--tx-1)`; el foco ya lo da `:focus-visible` global.
- **JSON-LD.** `publisher` como `Organization` en las dos entradas de `@graph`.
- **`verificar.sh`.** Como en los demás cambios de `web/`, las comprobaciones van en `verificar.sh` (que además corre `node --test test/`). En «Marca», un bucle sobre las cuatro páginas que busca `<a href="https://palyris.com/">Palyris</a>` dentro del `<footer class="lp-foot">` y una comprobación en Python de que cada entrada del JSON-LD tiene ese `publisher`.
- **`sitemap.xml`.** `lastmod` 2026-11-28 en `/`, `/privacidad` y `/unirse`, que cambian.

## Archivos

- modificar web/public/index.html — pie con Palyris y `publisher` en el JSON-LD
- modificar web/public/unirse.html — pie con Palyris
- modificar web/public/404.html — pie con Palyris
- modificar web/generar_privacidad.py — pie con Palyris en la plantilla de la política
- modificar web/public/privacidad.html — regenerada con `python3 web/generar_privacidad.py`
- modificar web/public/landing.css — estilo del enlace del pie
- modificar web/public/sitemap.xml — `lastmod` de las páginas que cambian
- modificar web/verificar.sh — comprobaciones del pie y del `publisher`

## Tareas

- [x] T1: Pie con Palyris en la política, desde su generador
  - files: web/generar_privacidad.py, web/public/privacidad.html
  - ac: AC1, AC2
  - verify: python3 web/generar_privacidad.py --comprobar
- [x] T2: Pie con enlace a Palyris en la landing, /unirse y la 404, con su estilo y su comprobación
  - files: web/public/index.html, web/public/unirse.html, web/public/404.html, web/public/landing.css, web/verificar.sh
  - ac: AC1, AC4, AC5
  - verify: bash web/verificar.sh
- [x] T3: Palyris como publisher en el JSON-LD
  - files: web/public/index.html, web/public/sitemap.xml, web/verificar.sh
  - ac: AC3, AC4
  - verify: bash web/verificar.sh

## Riesgos

- R1: el subrayado de 2 px pesa demasiado sobre el texto de 9,5 px de `.t-label-s` — se ajusta grosor y separación y se revisa a ojo en los dos temas.

## Cierre

### Resumen

El pie de las cuatro páginas de frecu.app (`index.html`, `unirse.html`, `404.html` y `privacidad.html`, esta desde `generar_privacidad.py`) dice «Hecho en Colombia · Un producto de Palyris · © 2026 Frecu», con «Palyris» enlazado a `https://palyris.com/`. En `landing.css`, el enlace va en `--tx-1` con subrayado lima de 1,5 px; al pasar el puntero el subrayado toma el color del texto y el foco usa el `:focus-visible` global. El JSON-LD de `index.html` declara a Palyris (`Organization`) como `publisher` de `MobileApplication` y `WebSite`, con `author` intacto, y `sitemap.xml` pasa a `lastmod` 2026-11-28. `verificar.sh` comprueba en «Marca» el pie de las cuatro páginas y el `publisher` (las dos comprobaciones se vieron fallar antes del cambio); `bash web/verificar.sh` pasa, con `node --test` en 32 de 32. Revisado en el navegador en tema claro y oscuro, a 800 y a 375 px: la línea no desborda (ancho del documento 375), el hover y el anillo de foco se ven, y el cuerpo de la política no cambió.

### Desviaciones

- La línea usa espacios duros (`Colombia&nbsp;·`, `Palyris</a>&nbsp;·`, `©&nbsp;2026&nbsp;Frecu`): mide 406 px y a 375 px partía entre «©» y «2026». Ahora parte después de «Palyris ·». Por eso T2 sumó a su alcance `generar_privacidad.py` y `privacidad.html`.
- El enlace va en `--tx-1` (no en `--tx-2` como decía el Diseño), como pide AC5; el hover cambia el color del subrayado en lugar del color del texto.

### Decisiones

- Las comprobaciones van en `web/verificar.sh`, como en los demás cambios de `web/`, y no en un test de `web/test/`; por eso Specty marca AC1–AC4 sin test con su id.
- El pie queda solo en español: la landing no tiene i18n propio y el inglés de la política vive en su cuerpo.

### Pendientes

- Desplegar `web/` con wrangler para que el cambio llegue a frecu.app (no se desplegó).
