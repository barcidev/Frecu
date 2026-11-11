---
kind: standard
epic: 20261111-landing-de-frecu-en-frecu-app
slice: C2
---

# Fuentes propias: Archivo, Martian Mono y Doto en woff2 con su OFL, `fuentes.css` y sin Google Fonts

## Objetivo

La landing de `web/public` deja de pedir fuentes a Google: Archivo, Martian Mono y Doto se sirven desde el propio sitio en woff2, con su licencia OFL al lado, y se ven igual que en el prototipo (Archivo ancho, etiquetas en Martian Mono y numerales en Doto).

## Fuera de alcance

- `web/public/privacidad.html` y `web/public/404.html`: los crea C3, que enlaza `fuentes.css`.
- Cabeceras de caché para `fonts/`: las pone C4 en `_headers`.
- Recortar las fuentes a un subconjunto de glifos.
- Cambiar `vendor/base.css` o los nombres de familia.

## Supuestos

- A1: Los ttf de `assets/fonts/` son variables con los ejes del prototipo, comprobados con fonttools: Archivo `wght` 100–900 y `wdth` 62–125; Martian Mono `wght` 100–800 y `wdth` 75–112.5; Doto `wght` 100–900 y `ROND` 0–100.
- A2: `ROND` no necesita declararse en `@font-face`: `base.css` lo fija con `font-variation-settings: 'ROND' 100`.
- A3: Con un solo archivo por familia y sin cursivas, basta un `@font-face` por familia con `font-style: normal`; las cursivas se sintetizan igual que con Google Fonts, que tampoco las pedía.

## Criterios de aceptación

- AC2: CUANDO se carga cualquier página de `web/public` ENTONCES no se pide nada fuera del propio sitio: ni Google Fonts ni rutas `../prototipo`; Archivo, Martian Mono y Doto salen de `fonts/` con su licencia OFL al lado, y Archivo conserva su eje de ancho (`font-stretch: 125%`).

## Diseño

- `web/public/fonts/<familia>/` (`archivo`, `martianmono`, `doto`) tiene el woff2 convertido del ttf de `assets/fonts/` con `fonttools ttLib.woff2 compress` (brotli) y una copia de su `OFL.txt`.
- `web/public/fuentes.css` declara un `@font-face` por familia con `font-display: swap`, `font-style: normal` y `format('woff2')`: `'Archivo'` (`font-weight: 100 900`, `font-stretch: 62% 125%`), `'Martian Mono'` (`font-weight: 100 800`, `font-stretch: 75% 112.5%`) y `'Doto'` (`font-weight: 100 900`). Los nombres coinciden con `--f-ui`, `--f-mono` y `--f-dot` de `vendor/base.css`.
- `web/public/index.html` quita los dos `preconnect` y la hoja de fonts.googleapis.com; precarga Archivo (`<link rel="preload" as="font" type="font/woff2" crossorigin>`) y enlaza `fuentes.css` antes de `vendor/base.css`.
- `web/verificar.sh` gana un bloque «Fuentes», justo después de «Rutas»: nada en `web/public` contiene fonts.googleapis.com ni fonts.gstatic.com, existen los tres woff2 con su OFL, y `fuentes.css` declara las tres familias.

## Archivos

- crear web/public/fonts/archivo/Archivo.woff2 — Archivo variable en woff2
- crear web/public/fonts/archivo/OFL.txt — licencia de Archivo
- crear web/public/fonts/martianmono/MartianMono.woff2 — Martian Mono variable en woff2
- crear web/public/fonts/martianmono/OFL.txt — licencia de Martian Mono
- crear web/public/fonts/doto/Doto.woff2 — Doto variable en woff2
- crear web/public/fonts/doto/OFL.txt — licencia de Doto
- crear web/public/fuentes.css — `@font-face` de las tres familias con sus rangos de peso y ancho
- modificar web/public/index.html — quitar Google Fonts, precargar Archivo y enlazar `fuentes.css`
- modificar web/verificar.sh — bloque «Fuentes»

## Tareas

- [x] T1: Fuentes en woff2 con su OFL en `web/public/fonts/`, `fuentes.css` y `index.html` sin Google Fonts
  - files: web/public/fonts/archivo/Archivo.woff2, web/public/fonts/archivo/OFL.txt, web/public/fonts/martianmono/MartianMono.woff2, web/public/fonts/martianmono/OFL.txt, web/public/fonts/doto/Doto.woff2, web/public/fonts/doto/OFL.txt, web/public/fuentes.css, web/public/index.html
  - ac: AC2
  - verify: test -f web/public/fonts/archivo/Archivo.woff2 && test -f web/public/fonts/doto/Doto.woff2 && test -f web/public/fonts/martianmono/MartianMono.woff2 && grep -q 'fuentes.css' web/public/index.html && ! grep -rq 'fonts.googleapis.com' web/public
- [ ] T2: `web/verificar.sh` comprueba que no hay Google Fonts y que están las fuentes, sus OFL y las tres familias en `fuentes.css`
  - files: web/verificar.sh
  - ac: AC2
  - verify: bash web/verificar.sh

## Riesgos

- R1: Un rango de `font-stretch` o `font-weight` que no coincida con el eje haría que el navegador sintetice o recorte el ancho — los rangos salen de los ejes reales del `fvar` y AC2 se revisa con una captura en Chrome.
