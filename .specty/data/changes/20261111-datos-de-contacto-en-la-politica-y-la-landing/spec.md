---
kind: standard
---

# Datos de contacto en la política y la landing

## Objetivo

La política de privacidad y la landing de `frecu.app` publican los datos reales de contacto: responsable Jorge Palacio Barcinilla y correo `contacto@frecu.app` (Email Routing de Cloudflare, que reenvía al correo personal), con fecha del 11 de noviembre de 2026 y edad mínima de 13 años. Los correos de la política salen como enlaces `mailto:` y `verificar.sh` impide publicar una página con datos sin llenar.

## Fuera de alcance

- El `wrangler deploy` real y la configuración de Email Routing en Cloudflare (ya hecha).
- Tocar `cloud/`, `lib/` o `test/`.
- Publicar las notas «>» de borrador de `docs/privacidad.md`: se quedan en el Markdown.

## Supuestos

- A1: `contacto@frecu.app` ya reenvía al correo personal del responsable mediante Email Routing de Cloudflare.
  - impacto: medio

## Criterios de aceptación

- AC1: CUANDO se genera `web/public/privacidad.html` desde `docs/privacidad.md` ENTONCES no queda ningún marcador entre corchetes (`class="todo"`) en español ni en inglés, aparece Jorge Palacio Barcinilla como responsable, la fecha del 11 de noviembre de 2026 y la edad mínima de 13 años, y cada correo del texto sale como `<a href="mailto:…">…</a>`.
- AC2: CUANDO se abre la landing ENTONCES el enlace «Contacto» del pie apunta a `mailto:contacto@frecu.app`.
- AC3: CUANDO algún html de `web/public/` contiene `class="todo"` o `[correo de contacto]` ENTONCES `bash web/verificar.sh` lo marca como fallo y sale con 1; con los datos llenos, `bash web/verificar.sh --deploy` pasa, incluido el dry-run de wrangler 4.160.0.

## Diseño

- **`docs/privacidad.md`.** Se aplica el parche de datos y se llenan los 8 marcadores en español e inglés.
- **`web/generar_privacidad.py`.** En `inline`, tras escapar, los correos (`usuario@dominio.tld`) pasan a `<a href="mailto:correo">correo</a>`.
- **`web/verificar.sh`.** En el bloque «Páginas», una comprobación que busca `class="todo"` y `[correo de contacto]` en `public/*.html`.

## Archivos

- modificar docs/privacidad.md — llenar los marcadores entre corchetes en español e inglés
- modificar web/generar_privacidad.py — convertir en enlace `mailto:` los correos del texto
- modificar web/public/privacidad.html — regenerada con `python3 web/generar_privacidad.py`
- modificar web/public/index.html — enlace «Contacto» del pie a `mailto:contacto@frecu.app`
- modificar web/verificar.sh — en «Páginas», ningún html de `public/` con `class="todo"` ni `[correo de contacto]`

## Tareas

- [x] T1: Datos de contacto en la política y la landing, sin marcadores por llenar
  - files: docs/privacidad.md, web/generar_privacidad.py, web/public/privacidad.html, web/public/index.html, web/verificar.sh
  - ac: AC1, AC2, AC3
  - verify: bash web/verificar.sh --deploy
