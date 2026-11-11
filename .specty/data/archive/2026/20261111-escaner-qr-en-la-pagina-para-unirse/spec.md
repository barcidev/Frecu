---
kind: standard
---

# Escáner QR en la página para unirse

## Objetivo

En `frecu.app/unirse` el invitado puede escanear ahí mismo el QR que le muestra el anfitrión, sin salir a la cámara del teléfono. El botón «Escanear QR» pasa a ser la acción principal y pegar el enlace queda como alternativa. El escáner es el de la app (retícula, haz, bloqueo con check y tarjeta «Frecu encontrada · por internet») sobre la cámara trasera real, y la imagen nunca sale del navegador.

## Fuera de alcance

- Unirse a frecus solo de red local desde el navegador: ese QR muestra un aviso para usar la app.
- Linterna, zoom o elegir otra cámara en el escáner web.
- Leer un QR desde una foto de la galería.
- Cambios en la app Flutter (`lib/`, `test/`), en `cloud/` y en `web/public/vendor/` (copias literales de Portadora).
- Desplegar el sitio (`wrangler deploy` real).

## Supuestos

- A1: el QR de invitación de la app es la URI `frecu://join?…` de `BuildInviteQr.buildUri` (`x` id de internet de 32 hex, `c` código, `n` semitono, `name` nombre); el escáner también acepta el enlace https `/j/<32 hex>#c=…` que ya acepta el campo.
  - impacto: alto
- A2: de `frecu://join` solo pasan al destino `c`, `n` y `name`, como `inviteLink` en `invite_sheet.dart`; `h`, `p`, `r`, `ws` y `wk` (la clave del Wi-Fi) no se reenvían.
- A3: `BarcodeDetector` con `qr_code` cuando el navegador lo trae; si no (Safari en iPhone, Firefox), jsQR 1.4.0 (Apache-2.0) servido desde `/vendor-qr/jsQR.js` y cargado solo al necesitarlo con un `<script>` creado al vuelo ('self').
  - impacto: alto
- A4: Cloudflare aplica `! Permissions-Policy` en la regla `/unirse` para quitar la cabecera heredada de `/*`; `/unirse.html` redirige a `/unirse`, así que basta la regla de `/unirse`.
- A5: decodificar 8–10 veces por segundo sobre un canvas reducido (lado mayor ≤ 640 px) basta para leer el QR sin calentar el teléfono.
- A6: el escáner es siempre de noche (`data-theme="dark"`) aunque la página esté de día.

## Criterios de aceptación

- AC1: CUANDO se abre `/unirse` ENTONCES la acción principal es el botón «Escanear QR», encima del campo «Pega el enlace de la invitación», que queda como alternativa.
  - test: manual
- AC2: CUANDO se toca «Escanear QR» y el navegador da la cámara ENTONCES se abre a pantalla completa y de noche el escáner con el video de la cámara trasera (`<video playsinline muted>`), la retícula con el haz, «Atrás» y el texto «Apunta al QR que muestra el anfitrión en su teléfono.».
  - test: manual
- AC3: CUANDO el escáner lee un QR de invitación válido ENTONCES la retícula se cierra en `lock` con el check y aparece la tarjeta «Frecu encontrada · por internet» con el nombre de la frecu (si viene en `name`) y el botón «Entrar», que lleva al destino en `UNIRSE_BASE`.
  - test: manual
- AC4: CUANDO se cierra el escáner con «Atrás» o se sale de la página ENTONCES todos los tracks de la cámara se detienen.
  - test: manual
- AC5: CUANDO `leerInvitacion` recibe `frecu://join?…` con `x` (32 hex) y `c` ENTONCES devuelve `https://unirse.frecu.app/j/<x>#c=<c>&n=<n>&name=<name>` con los valores codificados, sin `n` ni `name` si no vienen, y sin `h`, `p`, `r`, `ws` ni `wk`.
- AC6: CUANDO el QR es `frecu://join` sin `x` ENTONCES el error es `solo-red-local` con «Esta frecu es solo de la red local: únete desde la app Frecu.»; CUANDO es cualquier otro texto ENTONCES el escáner dice «Ese QR no es una invitación de Frecu.», en un banner como los de la app.
- AC7: CUANDO el navegador no trae `BarcodeDetector` ENTONCES el escáner carga `/vendor-qr/jsQR.js` (jsQR 1.4.0, integridad igual a la de npm, con su `LICENSE` al lado) y lo usa; una prueba de node decodifica con ese archivo la imagen de un QR `frecu://join`.
- AC8: CUANDO no hay `getUserMedia`, el permiso se niega, no hay HTTPS o no hay ni `BarcodeDetector` ni jsQR ENTONCES el escáner muestra «No pudimos abrir la cámara. Revisa el permiso o pega el enlace.» y deja volver al campo.
  - test: manual
- AC9: CUANDO se pide `/unirse` ENTONCES sale una sola `Permissions-Policy`, con `camera=(self)`, y `/` la sigue negando con `camera=()`; `/vendor-qr/*` lleva su caché; `web/verificar.sh` comprueba la cabecera y que existan `vendor-qr/jsQR.js` y su `LICENSE`.
- AC10: CUANDO se lee la política de privacidad ENTONCES «Este sitio web» y «This website» dicen que en `/unirse` se puede usar la cámara para leer el QR, que la imagen se procesa solo en el navegador y que no se guarda ni se envía.
- AC11: CUANDO se usa `/unirse` con el escáner en Chrome a 375 y 1440 px ENTONCES no hay errores de consola ni de CSP.
  - test: manual

## Diseño

- `unirse.js` (módulo, puro en su parte exportada): `leerInvitacion` suma `frecu://join` (`new URL`, host `join`); error nuevo `solo-red-local`. `MENSAJES_QR` lleva los textos del escáner («Ese QR no es una invitación de Frecu.», «A ese QR le falta el código de la frecu.», el de red local). `resumenFrecu(destino)` saca `nombre` y `nota` (semitono → «La4», con los nombres de `RoomNote`) del fragmento para la tarjeta. El botón «Escanear QR» importa `escaner.js` al vuelo.
- `escaner.js` (módulo nuevo): monta la sección `.view.v-scan[data-theme=dark]` con `<video class="cam" playsinline muted>`, `.scan-top` (appbar con «Atrás»), `.reticle` con `.cn a/b/c/d`, `.beam`, `.found` y `.scan-bottom`, con las clases de `vendor/screens.css` (que `unirse.html` pasa a cargar). Pide `getUserMedia({ video: { facingMode: 'environment' } })`, elige lector (`BarcodeDetector` o jsQR cargado con `<script src="/vendor-qr/jsQR.js">`), dibuja el video en un canvas reducido y decodifica cada ~110 ms. Al leer: `leerInvitacion`; si sirve, `lock` y tarjeta con «Entrar» (`location.assign`); si no, banner `alert` y sigue escaneando. Cierra con «Atrás», Escape o `pagehide`, deteniendo los tracks. Los textos variables entran con `textContent`.
- `landing.css`: la sección se fija a pantalla completa (`position: fixed; inset: 0; z-index` alto), centra la retícula en la ventana y bloquea el scroll del cuerpo mientras está abierta.
- `_headers`: regla `/unirse` con `! Permissions-Policy` y la misma lista con `camera=(self)`; regla `/vendor-qr/*` con caché de un día.

## Archivos

- modificar web/public/unirse.html — botón «Escanear QR» como acción principal, campo como alternativa, carga de `vendor/screens.css` y consejo del QR actualizado.
- modificar web/public/unirse.js — `leerInvitacion` con `frecu://join`, `MENSAJES_QR`, `resumenFrecu` y apertura del escáner.
- crear web/public/escaner.js — escáner a pantalla completa con la cámara, lectura con BarcodeDetector o jsQR y apagado de la cámara.
- crear web/public/vendor-qr/jsQR.js — jsQR 1.4.0 de npm (`dist/jsQR.js`), copia literal.
- crear web/public/vendor-qr/LICENSE — licencia Apache-2.0 de jsQR.
- modificar web/public/landing.css — estilos del escáner a pantalla completa en la página y del botón principal.
- modificar web/public/_headers — cámara para el propio sitio solo en `/unirse` y caché de `/vendor-qr/*`.
- modificar web/public/sitemap.xml — `lastmod` de `/unirse` y `/privacidad`.
- modificar web/test/unirse.test.mjs — pruebas de `frecu://join`, `solo-red-local`, `MENSAJES_QR` y `resumenFrecu`.
- crear web/test/escaner.test.mjs — jsQR decodifica la imagen de un QR `frecu://join` y la lleva a su destino.
- crear web/test/qr-invitacion.txt — matriz de módulos del QR de prueba (generada una vez con el paquete `qrcode`).
- modificar web/verificar.sh — comprueba `vendor-qr/jsQR.js`, su `LICENSE` y la cámara solo en `/unirse`.
- modificar web/README.md — documenta el escáner, jsQR y la cabecera de la cámara.
- modificar docs/privacidad.md — la cámara en `/unirse`, en español e inglés.
- modificar web/public/privacidad.html — regenerada con `python3 web/generar_privacidad.py`.

## Tareas

- [x] T1: `leerInvitacion` acepta `frecu://join` y da los mensajes del escáner
  - files: web/public/unirse.js, web/test/unirse.test.mjs
  - ac: AC5, AC6
  - verify: node --test web/test/unirse.test.mjs
- [x] T2: jsQR servido desde el sitio, con su licencia y su prueba de decodificación
  - files: web/public/vendor-qr/jsQR.js, web/public/vendor-qr/LICENSE, web/test/escaner.test.mjs, web/test/qr-invitacion.txt
  - ac: AC7
  - verify: node --test web/test/escaner.test.mjs
- [x] T3: Escáner a pantalla completa en `/unirse`
  - files: web/public/unirse.html, web/public/unirse.js, web/public/escaner.js, web/public/landing.css
  - ac: AC1, AC2, AC3, AC4, AC8, AC11
  - verify: bash web/verificar.sh
- [x] T4: Cámara permitida solo en `/unirse` y comprobada en `verificar.sh`
  - files: web/public/_headers, web/verificar.sh, web/README.md
  - ac: AC9
  - verify: bash web/verificar.sh --deploy
- [x] T5: La política de privacidad cuenta lo de la cámara
  - files: docs/privacidad.md, web/public/privacidad.html, web/public/sitemap.xml
  - ac: AC10
  - verify: bash web/verificar.sh

## Riesgos

- R1: `! Permissions-Policy` podría no quitar la cabecera de `/*` en `wrangler dev` — se comprueba con curl que `/unirse` sale con una sola.
- R2: Chrome sin interfaz quizá no lea el QR del video falso — se prueba la lectura con jsQR en node y, si se puede, con un `.y4m` de un QR de prueba.
- R3: en iPhone el video sin `playsinline` abre el reproductor nativo — el `<video>` lleva `playsinline muted autoplay`.
- R4: la caja de `.reticle` está pensada para el teléfono del prototipo (`top: 330px`) — `landing.css` la centra en la ventana.

## Cierre

### Resumen

`/unirse` tiene como acción principal «Escanear QR» (aparece con JavaScript), con la nota «La cámara se pedirá solo al escanear. La imagen no sale de tu navegador.» y debajo «o pega el enlace»: el campo queda como alternativa con «Entrar» secundario. `escaner.js` (módulo cargado al tocar) abre a pantalla completa y de noche el escáner de la app con las clases de `vendor/screens.css` sobre un `<video playsinline muted>` de `getUserMedia({ video: { facingMode: 'environment' } })`. Lee un cuadro de 640 px como mucho cada 110 ms con `BarcodeDetector` (`qr_code`) o, sin él, con jsQR 1.4.0, que se carga solo entonces desde `/vendor-qr/jsQR.js` (integridad igual a la de npm, con su LICENSE). Con un QR válido la retícula pasa a `lock` con el check y aparece «Frecu encontrada · por internet» con el nombre, la nota y «Entrar». Un QR ajeno o uno de red local muestran su banner y siguen escaneando. Sin cámara o sin lector aparece «No pudimos abrir la cámara. Revisa el permiso o pega el enlace.» con «Pegar el enlace». «Atrás», Escape, «Entrar» y `pagehide` detienen los tracks. `leerInvitacion` acepta `frecu://join` (solo pasan `c`, `n` y `name`; sin `x` da `solo-red-local`). `_headers` permite `camera=(self)` solo en `/unirse`, la política cuenta lo de la cámara en los dos idiomas y `verificar.sh` comprueba jsQR, su licencia y la cabecera.

Verificado: 25 pruebas con `node --test` (18 de `unirse.test.mjs` y 7 de `escaner.test.mjs`, entre ellas jsQR decodificando un QR `frecu://join` de corrección H) y `bash web/verificar.sh --deploy` en verde. Con `wrangler dev` en el puerto 8841, curl confirma que `/unirse` sale con una sola `Permissions-Policy` con `camera=(self)` y que `/`, `/privacidad`, `/escaner.js` y `/vendor-qr/jsQR.js` la siguen negando; `/vendor-qr/jsQR.js` lleva `max-age=86400`. En Chrome sin interfaz con `--use-fake-ui-for-media-stream`, `--use-fake-device-for-media-stream` y `.y4m` de QR generados para la prueba:
- con BarcodeDetector a 375 px y con jsQR (BarcodeDetector quitado) a 1440 px lee el QR y muestra «Frecu encontrada · por internet · Ruta del domingo · La4»;
- «Entrar» navega a `https://unirse.frecu.app/j/<id>` (la petición se bloqueó en la prueba, sin el fragmento);
- un QR https ajeno muestra «Ese QR no es una invitación de Frecu.» y uno `frecu://join` sin `x` muestra el aviso de red local;
- «Atrás» deja los tracks en `ended`, y con el permiso negado sale el aviso y «Pegar el enlace» lleva el foco al campo;
- no hubo errores de consola ni de CSP. Las capturas en 375 y 1440 px se revisaron a ojo.

### Desviaciones

- `web/public/sitemap.xml` no cambió: su `lastmod` de `/unirse` y `/privacidad` ya era 2026-11-11.
- `web/test/escaner.test.mjs` se sumó a T3 con `specty scope add` para probar `elegirLector` y `medidasReducidas`.
- La persona sumó a `.specty/data/config.yaml` `lines.exclude` (`web/public/vendor/**`, `web/public/vendor-qr/**`) y `checks.exclude` (`web/public/vendor-qr/**`) para que la copia literal de jsQR no se mida; el guard de Specty no deja editar ese archivo al agente y queda sin commit en la worktree.

### Decisiones

- Los avisos CWE-79 de `escaner.js` (líneas 93, 101, 110 y 178) son plantillas constantes; el nombre de la frecu, los mensajes y la nota entran con `textContent`.
- De `frecu://join` no se reenvían `h`, `p`, `r`, `ws` ni `wk` (la clave del Wi-Fi): el destino es el mismo que `inviteLink` de la app, con los valores en `encodeURIComponent`.
- El escáner reutiliza el `MENSAJES` de la página en `MENSAJES_QR`, pero dice «Ese QR…» / «A ese QR le falta el código de la frecu.».
- La tarjeta muestra «Frecu sin nombre» si el QR no trae `name`, y la nota (semitono `n` desde Do4, con los nombres de `RoomNote`) si viene.
- La cámara sigue encendida con la tarjeta a la vista y se apaga al tocar «Entrar», «Atrás», Escape o al salir de la página.
- El QR de prueba de `web/test/qr-invitacion.txt` es la matriz de módulos (generada una vez con `qrcode` 1.5.4), para no necesitar dependencias en las pruebas.

### Pendientes

- Probar el escáner en teléfonos reales: Safari en iPhone (jsQR, `playsinline`) y Chrome en Android (BarcodeDetector), con el QR de la app.
- Desplegar el sitio (`bash web/verificar.sh --deploy && npx wrangler@4.160.0 deploy`) cuando la persona lo decida.
