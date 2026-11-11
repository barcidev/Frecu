---
kind: standard
epic: 20261111-invitado-web
slice: C1
---

# Página del invitado servida por el Worker: build de TypeScript, assets, fuentes, CSP, invitación con nombre recordado, «Abrir en la app» y avisos de enlace sin código o navegador sin soporte

## Objetivo

Quien abre el enlace de una frecu por internet (`/j/<id>#c=…`) ve la invitación del prototipo aprobado `docs/diseno/prototipo/invitado-web.html` en lugar de la página mínima de hoy: la frecu, su nota, «Tu nombre» recordado en ese navegador, «Entrar a la frecu» y «¿Tienes Frecu? Abrir en la app». Deja montado el código del invitado en TypeScript (`cloud/guest/`), su build con esbuild y los archivos estáticos del Worker, sobre los que C3 conecta la voz.

## Fuera de alcance

- Conectar: pedir el micrófono, el socket de invitado, TURN, la malla y la sala (C3). En este corte «Entrar a la frecu» guarda el nombre y llama a un punto de enganche vacío.
- Los avisos de rechazo del anfitrión, «fuera del aire» y «Fin de la transmisión» (C3).
- El participante web en la app (C2): no se toca `lib/` ni `test/` de Flutter.
- Desplegar el Worker o cambiar su dominio: lo decide el usuario.
- Un selector de tema o de idioma en la página: siguen al sistema y al navegador.

## Supuestos

- A1: `@cloudflare/vitest-plugin` da a las pruebas el binding `ASSETS` con la carpeta `[assets]` de `wrangler.toml`, así que `worker.test.ts` prueba `/j/<id>` de punta a punta (Worker → assets).
  - impacto: alto
- A2: Los scripts del prototipo (`engine.js`, `components.js`) se cargan como scripts clásicos; sus `const` y funciones de nivel superior (`UI`, `I`, `st`, `hydrate`, `Theme`, `installSprings`, `fmtHz`) son globales para el bundle IIFE, que los declara con `declare` y solo los usa después de `DOMContentLoaded`.
- A8: Las copias del motor y de las fuentes que ya publica la landing (`web/public/vendor/` y `web/public/fonts/`, revisadas y con su licencia OFL) son la fuente de la página del invitado: el build las copia, así no hay una tercera copia versionada. Se usa el esbuild que trae wrangler (0.28.2), sin declarar dependencias nuevas.
- A3: El idioma es el primero de `navigator.languages` que sea español o inglés; si no hay ninguno, español (el idioma base de la app). Las notas se nombran como en la app: Do, Re♭… en español; C, D♭… en inglés.
- A4: `style-src` permite `'unsafe-inline'` porque los componentes del prototipo usan atributos `style=` (como la landing). Los scripts nunca van en línea.
- A5: El nombre tiene como máximo 20 caracteres, como `Preferences.displayNameMaxLength`, y se guarda recortado en `localStorage` (`frecu-nombre`) al tocar «Entrar a la frecu».
- A6: Sin `n` en el enlace no se muestra el círculo de quintas; sin `name`, el título dice «Te invitaron a una frecu».
- A7: La página lee el id de `location.pathname` (`/j/<32 hex>`); el servidor no la modifica. Abierta en otra ruta, cuenta como enlace sin código.

## Criterios de aceptación

- AC1: CUANDO alguien abre `/j/<id>#c=…&n=…&name=…` en un navegador con micrófono y WebRTC ENTONCES ve la invitación del prototipo: la marca, «Por internet», la nota de la frecu en el círculo de quintas con sus Hz (si el enlace trae `n`), «Te invitaron a» con el nombre de la frecu (si trae `name`), el campo «Tu nombre» con la firma de señal que cambia mientras escribe, el contador `n/20` y «Lo recordamos en este navegador.», «Entrar a la frecu» (apagado mientras el nombre esté vacío) y «¿Tienes Frecu? Abrir en la app», un enlace a `frecu://join?x=<id>&c=…` (con `n` y `name` si vienen). Al tocar «Entrar a la frecu» el nombre se guarda en ese navegador y la próxima vez el campo ya lo trae; si el navegador no deja guardar, la página funciona igual. Usa el diseño Portadora, claro u oscuro según el sistema, en español o inglés según el navegador. El Worker responde `/j/<id>` con la página y una CSP con `script-src 'self'` sin `'unsafe-inline'`; la página no carga nada de terceros (scripts, estilos y fuentes salen del mismo Worker), el código de la frecu nunca llega al servidor y un id mal formado sigue respondiendo `400`.
- AC2: CUANDO al enlace le falta el código ENTONCES ve el aviso «Al enlace le falta el código de la frecu.» en lugar del campo, sin «Entrar a la frecu». CUANDO el navegador no tiene `getUserMedia` o `RTCPeerConnection` ENTONCES ve «Este navegador no deja usar el micrófono. Abre el enlace en Chrome o Safari.» con el botón «Copiar enlace», que copia el enlace completo (con el fragmento) y lo confirma con «Enlace copiado».

## Diseño

- **Dónde vive.** Las fuentes del invitado están en `cloud/guest/`: TypeScript sin dependencias de UI más su HTML, su CSS y su `_headers`. `npm run build` arma `cloud/build/public/` (ignorado por la regla `build/` del repositorio): copia `invitado.html`, `invitado.css` y `_headers`, copia de `web/public/` `vendor/engine.js`, `vendor/components.js`, `vendor/base.css`, `vendor/ui.css`, `vendor/screens.css`, `fuentes.css` y `fonts/` (woff2 con su `OFL.txt`), y empaqueta `guest/invitado.ts` como IIFE en `invitado.js` con esbuild. `wrangler.toml` corre el build en `[build]` (dev y deploy) y sirve esa carpeta con `[assets]` (`binding = "ASSETS"`, `html_handling = "none"`, `run_worker_first = ["/rooms/*", "/j/*"]`). `npm test` construye antes de `vitest run`; `npm run typecheck` revisa el Worker y, con `guest/tsconfig.json` (DOM), el invitado.
- **Página (`guest/invitado.html`).** Carga `/invitado.js` en `<head>` sin `defer` (pone el tema del sistema antes del primer pintado y espera a `DOMContentLoaded` para lo demás), `/fuentes.css`, `/vendor/base.css`, `ui.css`, `screens.css` e `/invitado.css`; al final del `<body>`, `/vendor/engine.js` y `/vendor/components.js`. Rutas absolutas porque se sirve en `/j/<id>`. Ningún script en línea ni manejadores `on…=`.
- **Estilos (`guest/invitado.css`).** Las reglas propias de la invitación del prototipo (`.wj-*`) y el marco de página: la vista ocupa el alto de la pantalla (`100dvh`, máximo 480 px de ancho y centrada en computador), respeta las zonas seguras y el dock queda abajo sin tapar el campo en pantallas bajas; el «Abrir en la app» es un `<a class="btn btn-ghost">`.
- **`guest/_headers`.** `nosniff`, CSP y caché para los assets (fuentes un año e inmutables; lo demás 5 minutos), como la landing.
- **Módulos del invitado.**
  - `invite.ts` (puro, sin DOM): `parseInvite(pathname, hash)` → `{ id, code, note?, roomName? }` o `{ error: "missingCode" }`; `appLink(invite)` → `frecu://join?x=…&c=…[&n=…][&name=…]`; `noteFromSemitone(n, lang)` → nombre, octava, Hz y hora del círculo de quintas (`pitchClass * 7 % 12`, más 12 en la octava 5), como `RoomNote`; `loadName(storage)` y `saveName(storage, name)` sobre una interfaz `getItem`/`setItem` (clave `frecu-nombre`, recorta a 20, nunca lanzan); `supportsVoice({ mediaDevices, RTCPeerConnection })`; `esc()` para todo texto que venga del enlace o del almacenamiento.
  - `i18n.ts` (puro): `pickLang(languages)` y los textos `es` y `en` de la invitación y los avisos, tomados de las claves de slang cuando existen («Por internet», «Tu nombre»).
  - `invitado.ts`: tema del sistema al cargar (y lo sigue si cambia, con `Theme.refresh()`); en `DOMContentLoaded` elige idioma (`<html lang>`, título), decide la pantalla (sin código → aviso; sin soporte → aviso con «Copiar enlace»; si no, la invitación), la arma con `UI.*` como `invite()` de `invitado-web.js`, la hidrata y conecta el campo (firma, contador, botón, Enter), «Copiar enlace» (`navigator.clipboard`, y si no, un `textarea` con `execCommand('copy')`) y `onEnter(invite, name)`: guarda el nombre y llama a `enterRoom`, el punto de enganche que C3 reemplaza por la sesión.
- **Worker.** `/j/<id>` valida el id (`400` si no son 32 hex) y responde `env.ASSETS.fetch("/invitado.html")` con `Content-Type` HTML, `Cache-Control: public, max-age=300`, `Referrer-Policy: no-referrer`, `X-Content-Type-Options: nosniff`, `Permissions-Policy: microphone=(self)` y la CSP `default-src 'none'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data:; font-src 'self'; connect-src 'self' wss://<host>; media-src 'self' blob:; base-uri 'none'; form-action 'none'; frame-ancestors 'none'`. Se borra `join_page.ts`.
- **Pruebas.** `test/guest.test.ts` (vitest, en el runtime de Workers): `parseInvite`, `appLink`, `noteFromSemitone`, `loadName`/`saveName` con un almacenamiento que lanza, `supportsVoice`, `esc`, `pickLang` y que `es` y `en` tengan las mismas claves. `test/worker.test.ts`: `/j/<id>` sirve la página con la CSP y las cabeceras, sin scripts en línea ni URLs de terceros, y los assets que referencia (`/invitado.js`, `/invitado.css`, `vendor/`, `fuentes.css` y las fuentes) existen. Lo visual se revisa a mano con `npm run dev`.

## Archivos

- crear cloud/guest/invite.ts — enlace, enlace a la app, nota, nombre recordado, soporte y escape (puro).
- crear cloud/guest/i18n.ts — idioma y textos es/en.
- crear cloud/test/guest.test.ts — pruebas de `invite.ts` e `i18n.ts` (AC1, AC2).
- modificar cloud/package.json — scripts `build` (arma `build/public`), `test` (con build) y `typecheck` (Worker e invitado).
- crear cloud/guest/tsconfig.json — tipos del navegador para el invitado.
- crear cloud/guest/invitado.ts — tema, arranque, invitación, avisos y punto de enganche de «Entrar».
- crear cloud/guest/invitado.html — la página del invitado.
- crear cloud/guest/invitado.css — estilos propios de la invitación y marco de página.
- modificar cloud/wrangler.toml — `[build]` y `[assets]` con `ASSETS`, `html_handling` y `run_worker_first`.
- modificar cloud/worker-configuration.d.ts — el binding `ASSETS` (`wrangler types`).
- modificar cloud/src/index.ts — `/j/<id>` sirve la página del invitado con sus cabeceras.
- borrar cloud/src/join_page.ts — la reemplaza la página del invitado.
- modificar cloud/test/worker.test.ts — `/j/<id>` con la página, la CSP y sus assets (AC1).
- crear cloud/guest/_headers — CSP, `nosniff` y caché de los assets.
- modificar cloud/README.md — la página del invitado, el build y la ruta `/j/<id>`.

## Tareas

- [x] T1: Lógica del invitado: enlace, nota, nombre recordado, soporte, escape e idioma
  - files: cloud/guest/invite.ts, cloud/guest/i18n.ts, cloud/test/guest.test.ts
  - ac: AC1, AC2
  - verify: cd cloud && npx vitest run test/guest.test.ts && npx tsc --noEmit
- [x] T2: Página de invitación y su build con esbuild
  - files: cloud/package.json, cloud/guest/tsconfig.json, cloud/guest/invitado.ts, cloud/guest/invitado.html, cloud/guest/invitado.css
  - ac: AC1, AC2
  - verify: cd cloud && npm run build && npm run typecheck
- [x] T3: El Worker sirve `/j/<id>` con la página del invitado, su CSP y sus assets
  - files: cloud/wrangler.toml, cloud/worker-configuration.d.ts, cloud/src/index.ts, cloud/src/join_page.ts, cloud/test/worker.test.ts
  - ac: AC1
  - verify: cd cloud && npm test && npm run typecheck
- [x] T4: Cabeceras de los assets y README
  - files: cloud/guest/_headers, cloud/README.md
  - ac: AC1
  - verify: cd cloud && npm test

## Riesgos

- R1: Si el plugin de vitest no diera `ASSETS` (A1), la prueba de `/j/<id>` no podría leer la página — mitigación: se ajusta la configuración de assets de Miniflare en `vitest.config.ts` con `specty scope add` y se anota como desviación.
- R2: Los globales del prototipo no son módulos y pueden chocar con nombres del bundle — mitigación: el bundle es IIFE (sus nombres quedan dentro) y solo usa los globales que declara.
- R3: En navegadores dentro de otras apps `navigator.clipboard` puede no existir — mitigación: copia con un `textarea` y `execCommand('copy')`; si tampoco puede, deja el enlace seleccionado.
- R4: Si cambian las copias de `web/public/vendor/`, cambia también la página del invitado — se acepta: son la misma versión revisada del motor; las pruebas de `worker.test.ts` comprueban que los assets existen.

## Cierre

### Resumen

- `cloud/guest/`: `invite.ts` (enlace, enlace a la app, nota, nombre recordado, soporte y escape) e `i18n.ts` (idioma y textos es/en), puros y probados en `test/guest.test.ts`; `invitado.ts`, `invitado.html` e `invitado.css` arman la invitación y los avisos del prototipo con el motor Portadora, siguen el tema del sistema y el idioma del navegador, y dejan `enterRoom` como punto de enganche para C3.
- `npm run build` arma `cloud/build/public/` con esbuild y las copias de `web/public/` (vendor, fuentes, `fuentes.css`, favicon); `wrangler.toml` lo corre en `[build]` y lo sirve con `[assets]` (`ASSETS`, `run_worker_first` para `/rooms/*` y `/j/*`).
- El Worker responde `/j/<id>` con `invitado.html` y su CSP (`script-src 'self'`, `connect-src 'self' wss://<host>`); `join_page.ts` ya no existe. `worker.test.ts` prueba la página, la CSP, la ausencia de scripts en línea y de terceros, y que existan sus assets.
- Revisada a mano en el navegador (375 × 812, claro y oscuro): invitación con nota y nombre, nombre recordado tras recargar, aviso sin código y aviso sin soporte con «Copiar enlace»; sin errores de CSP.

### Desviaciones

- `cloud/guest/_headers` se creó en T2 (no en T4) porque el build lo copia.
- `invitado.css` se tocó en T3: `base.css` del prototipo da a `<main>` `padding: 0 64px 120px`, y `.gw` lo anula.
- Además de las fuentes, el build copia `favicon.svg` de `web/public/`.

### Decisiones

- No hay copias versionadas del motor ni de las fuentes en `cloud/`: el build las toma de `web/public/`, la versión revisada que ya publica la landing; `build/` ya lo ignora el repositorio.
- No se declaró `esbuild`: se usa el que trae wrangler, sin tocar `package-lock.json`.
- El aviso de Specty sobre `innerHTML` en `invitado.ts` (CWE-79) se revisó: todo texto del enlace o del almacenamiento pasa por `esc()`, y la CSP sin `unsafe-inline` en scripts bloquea manejadores en línea.
- Si no se puede copiar el enlace, la página lo deja a la vista y seleccionado.

### Pendientes

- P244: `wrangler dev` no arranca por las constantes exportadas con nombre en `src/index.ts` (ya pasaba en develop); puede afectar `wrangler deploy`.
- P245: la clave `brand` de `i18n.ts` no se usa.
- Ver la página en teléfonos reales (C7) y conectar «Entrar a la frecu» (C3).
