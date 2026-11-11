---
kind: standard
---

# Ajustes de la landing: Frecu con mayúscula, página para unirse e intro de arranque

## Objetivo

En frecu.app la palabra de marca junto al logo pasa a «Frecu». La landing gana un acceso «Unirse a una frecu» que lleva a una página nueva, `/unirse`, donde el invitado pega el enlace de la invitación y entra desde el navegador al Worker del invitado web (`https://unirse.frecu.app`). Al entrar a la landing se ve una intro corta como el arranque de la app: la portadora plana se modula, se pliega en la marca y aparece «Frecu» con «Voz de grupo. Sin internet.».

## Fuera de alcance

- La página del invitado web en sí (Worker en `cloud/`, épica «Invitado web»): aquí solo se lleva hasta ella.
- `cloud/`, `lib/`, `test/` de Flutter y `web/public/vendor/` (copias del motor, no se editan).
- El texto corrido que usa «frecu» como sustantivo común («la misma frecu», «una frecu»).
- Desplegar el sitio (`wrangler deploy` real).
- La intro en privacidad, 404 y `/unirse`: solo va en la landing.

## Supuestos

- A1: el Worker del invitado vive en `https://unirse.frecu.app` y atiende `/j/<id>` con el código en el fragmento, como `inviteLink` de `lib/core/constants/cloud_config.dart`.
  - impacto: alto
- A2: el id de la frecu son 32 caracteres hexadecimales en minúscula (`CloudConfig.isRoomId`); se acepta un enlace de cualquier host (frecu.app, unirse.frecu.app o workers.dev), con o sin `https://` delante y con `/` final opcional.
- A3: si el campo está vacío, se muestra «Pega primero el enlace de la invitación.» en el mismo banner, en vez de uno de los dos errores de enlace.
- A4: la intro se decide en `tema.js` (en `<head>`, ya cargado sin `defer`) para que el contenido no se vea un instante antes de la capa; `tema.js` solo actúa en páginas con `data-intro` en `<html>`, y si `landing.js` no llega en 4 s deja ver el contenido.
- A5: la marca de la intro se dibuja con `drawSplash` del motor a 1,75× de velocidad y detenida antes de su propio fundido; la capa usa `data-theme="dark"`, así que el motor la pinta de noche aunque la página esté de día.

## Criterios de aceptación

- AC1: CUANDO se abre la landing, privacidad, 404 o `/unirse`, o se mira `og.png`, ENTONCES la palabra junto al logo dice «Frecu», y el texto corrido sigue diciendo «la misma frecu».
- AC2: CUANDO se abre la landing, ENTONCES la barra superior tiene, junto a «Muy pronto», un botón secundario «Unirse a una frecu» («Unirse» en teléfono) y el héroe tiene otra acción «Unirse a una frecu» bajo las tiendas, y ambos llevan a `/unirse`.
- AC3: CUANDO se abre `/unirse`, ENTONCES se ve la cabecera con la marca, el kicker, «Únete a una frecu.», la línea sobre el enlace o el QR del anfitrión, el campo «Pega el enlace de la invitación» con «Entrar» (y «Pegar» si el navegador puede leer el portapapeles) y las dos pistas; la página tiene canonical `https://frecu.app/unirse`, OG básico y está en `sitemap.xml`.
- AC4: CUANDO se pega un enlace con ruta `/j/<32 hex>` y fragmento con `c=` de cualquier host y se pulsa «Entrar», ENTONCES el navegador va a `https://unirse.frecu.app/j/<id>#<fragmento tal cual>`, sin enviar el código a ningún servidor antes.
- AC5: CUANDO el enlace no tiene esa ruta, ENTONCES aparece el banner de alerta «Ese enlace no es una invitación de Frecu.»; CUANDO tiene la ruta pero no `c=` en el fragmento, ENTONCES dice «Al enlace le falta el código de la frecu.».
- AC6: CUANDO se corre `node --test web/test/` (y `bash web/verificar.sh`), ENTONCES pasan las pruebas de la validación del enlace.
- AC7: CUANDO se entra a la landing por primera vez en la pestaña, ENTONCES una capa de noche a pantalla completa muestra la portadora que se pliega en la marca y luego «Frecu» con «Voz de grupo. Sin internet.», y en unos 3 s se funde mientras el contenido entra desde escala 1,03 y desenfoque de 6 px.
- AC8: CUANDO durante la intro se hace clic, se pulsa una tecla o se usa la rueda o se desliza, ENTONCES la intro se va enseguida con el mismo fundido.
- AC9: CUANDO se recarga en la misma pestaña, hay `prefers-reduced-motion` o no hay JavaScript, ENTONCES no hay intro y el contenido se ve desde el principio.
- AC10: CUANDO se sirve con `wrangler dev` y se recorren `/` y `/unirse` en Chrome sin interfaz a 1440 y 375 px, ENTONCES no hay errores de consola ni de CSP, y `bash web/verificar.sh --deploy` pasa.
  - test: manual

## Diseño

- Unirse: `unirse.js` es un módulo (`<script type="module">`, permitido por `script-src 'self'`) que exporta `UNIRSE_BASE = 'https://unirse.frecu.app'` y la función pura `leerInvitacion(texto)` → `{ ok: true, destino }` o `{ ok: false, error: 'vacio' | 'no-es-invitacion' | 'sin-codigo' }`; la parte del DOM solo corre si hay `document`. Usa `.field`, `.btn`, `.banner.alert` de `vendor/ui.css`. El formulario se maneja con `preventDefault` (la CSP tiene `form-action 'none'`) y lleva un `<noscript>`.
- Botones: `.lp-cta-2`, botón secundario de la app (fondo `bg-2`, borde `line-2`) a la altura del de «Muy pronto».
- Intro: `tema.js` pone `lp-intro` en `<html>` si hay `data-intro`, no hay movimiento reducido y `sessionStorage` no tiene `frecu-intro`; `landing.css` oculta `.lp-top`, `main` y `.lp-foot` con esa clase y pinta el fondo de noche. `landing.js` crea la capa (`.lp-intro-layer`, `data-theme="dark"`, `aria-hidden`) con un canvas `data-c="lpsplash"` y la marca, guarda `frecu-intro` y a los 2,4 s (o al saltar) pasa a `lp-intro-out`: la capa baja su opacidad en 500 ms y el contenido entra con escala 1,03 → 1 y desenfoque 6 px → 0; al acabar quita capa y clases.

## Archivos

- modificar web/public/index.html — marca «Frecu», botones a `/unirse` y `data-intro`
- modificar web/public/404.html — marca «Frecu»
- modificar web/generar_privacidad.py — marca «Frecu» en cabecera y pie
- modificar web/public/privacidad.html — regenerada con `python3 web/generar_privacidad.py`
- modificar web/og/og.html — marca «Frecu»
- modificar web/public/og.png — regenerada con `python3 web/generar_og.py`
- modificar web/public/apple-touch-icon.png — `generar_og.py` la reescribe junto a og.png
- crear web/public/unirse.html — página para unirse desde el navegador
- crear web/public/unirse.js — validación del enlace y redirección
- crear web/test/unirse.test.mjs — pruebas de `leerInvitacion` con `node --test`
- modificar web/public/landing.css — botón secundario, acción del héroe, página `/unirse` e intro
- modificar web/public/landing.js — intro de arranque
- modificar web/public/tema.js — decide la intro antes del primer pintado
- modificar web/public/sitemap.xml — `/unirse`
- modificar web/verificar.sh — archivos y SEO de `/unirse` y `node --test`
- modificar web/README.md — `/unirse`, la intro y las pruebas

## Tareas

- [x] T1: La marca dice «Frecu» en cabeceras, pies e imagen para compartir
  - files: web/public/index.html, web/public/404.html, web/generar_privacidad.py, web/public/privacidad.html, web/og/og.html, web/public/og.png, web/public/apple-touch-icon.png
  - ac: AC1
  - verify: bash web/verificar.sh
- [x] T2: Página `/unirse` con su validación probada y botones desde la landing
  - files: web/public/unirse.html, web/public/unirse.js, web/test/unirse.test.mjs, web/public/index.html, web/public/landing.css, web/public/sitemap.xml, web/verificar.sh, web/README.md
  - ac: AC2, AC3, AC4, AC5, AC6
  - verify: bash web/verificar.sh
- [x] T3: Intro de arranque en la landing
  - files: web/public/index.html, web/public/tema.js, web/public/landing.js, web/public/landing.css, web/README.md
  - ac: AC7, AC8, AC9, AC10
  - verify: bash web/verificar.sh --deploy

## Riesgos

- R1: en 375 px la barra superior no cabe con un botón más — en teléfono el botón dice solo «Unirse» y se revisa la captura.
- R2: si `landing.js` falla, el contenido quedaría oculto — `tema.js` quita `lp-intro` a los 4 s si la capa no existe.
- R3: el desenfoque de `main` cuesta en equipos lentos — dura 600 ms y las clases se quitan al acabar.

## Cierre

### Resumen

La palabra de marca junto al logo dice «Frecu» en la barra y el pie de la landing, en privacidad (regenerada), 404, `/unirse` y `og.png` (regenerada y revisada a ojo); el texto corrido sigue con «frecu». La landing lleva un botón secundario «Unirse a una frecu» («Unirse» en teléfono) junto a «Muy pronto» y otra acción igual bajo las tiendas, ambos a `/unirse`. `/unirse` (canonical, OG y sitemap) recibe el enlace, lo valida en el navegador con `leerInvitacion` de `unirse.js` (módulo, `UNIRSE_BASE = 'https://unirse.frecu.app'`) y hace `location.assign` a `https://unirse.frecu.app/j/<id>#<fragmento tal cual>`; si no sirve, muestra el banner `alert` con el mensaje de la app; «Pegar» aparece solo si existe `navigator.clipboard.readText`. 9 pruebas con `node --test` en `web/test/unirse.test.mjs`, que `verificar.sh` corre junto con los bloques «Marca» y «Unirse». La landing abre con la intro de la app (splash del motor a 1,75×, «Frecu» y «Voz de grupo. Sin internet.», siempre de noche) y se funde a los ~3 s con el fundido de Portadora. Verificado con `bash web/verificar.sh --deploy` y con `wrangler dev` (puerto 8823) en Chrome sin interfaz a 1440 y 375 px: la intro aparece y se va, se salta con tecla, clic y rueda, no vuelve al recargar, no sale con movimiento reducido ni sin JS, y es de noche aunque la página esté de día; los botones llevan a `/unirse`; `/unirse` muestra los dos errores y navega a `https://unirse.frecu.app/j/…#c=4821&n=Ruta%20del%20domingo` desde un enlace de workers.dev sin `https://`; sin errores de consola ni de CSP en `/`, `/unirse` y `/privacidad`.

### Desviaciones

- AC6 nombra `node --test web/test/`, pero Node 24 no acepta una carpeta: se corre `node --test web/test/*.test.mjs`.
- `landing.css` suma reglas para 375 px que no estaban en el plan: «Muy pronto» sin salto de línea, huecos más cortos en la barra y, por debajo de 400 px, sin el punto de «Muy pronto» y con el botón de tema de 36 px, para que la barra quepa con el botón nuevo.

### Decisiones

- `unirse.js` es un módulo ES (`<script type="module">`, permitido por `script-src 'self'`) para que la prueba importe la misma función que usa la página.
- El fragmento se copia del texto pegado, no de `URL.hash`, para no cambiar su codificación; el destino ignora la query del enlace pegado.
- Los avisos CWE-79 de `unirse.js` y `landing.js` son plantillas constantes: el mensaje del banner entra con `textContent` y la capa de la intro no lleva datos de nadie.
- El campo vacío muestra «Pega primero el enlace de la invitación.» (A3).

### Pendientes

- Ninguno de este cambio. El destino `https://unirse.frecu.app` funciona cuando la épica «Invitado web» despliegue su Worker en ese subdominio.
