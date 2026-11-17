---
kind: standard
epic: 20261117-compartir-solo-el-enlace-de-la-frecu-para-que
slice: C2
---

# Worker e invitado web: `guestPage` sirve la tarjeta Open Graph también en `/j/<id>` (título «Frecu», caché pública) y `withPreview` añade `og:image:type`, `og:image:width` y `og:image:height` (prueba en `cloud/test/preview.test.ts`); `shareContent`/`shareLink` de `cloud/guest/invite.ts` comparten solo `{url}`, se quita `shareText` de `cloud/guest/i18n.ts` y se ajusta `call.ts` y `guest-alias.test.ts`; se documenta en `cloud/README.md`. Desplegar el Worker queda para la persona

## Objetivo

El enlace largo `/j/<id>` también trae la tarjeta Open Graph (título «Frecu», la descripción fija y la imagen de Frecu), y la imagen de las dos rutas declara su tipo y su tamaño, para que los chats armen la vista previa con cualquiera de los dos enlaces. El invitado web, al tocar «Compartir enlace», comparte solo la URL, sin el texto «Únete a mi frecu…», como hará la app.

## Fuera de alcance

- Desplegar el Worker: lo hace la persona; queda anotado con `specty memory add`.
- La app (C1 de la épica): `InviteShareLink`, `shareLinkProvider` y las traducciones de slang.
- El título con nombre y nota del enlace corto y su `no-store`: no cambian.
- Abrir la app desde el enlace (`.well-known`, `cloud/src/app_links.ts` y su entrada en `ROUTES`): es otra épica.
- Cambiar la imagen `https://frecu.app/og.png` o la landing `web/`.

## Supuestos

- A1: `https://frecu.app/og.png` es PNG de 1200×630 (comprobado el 2026-11-17, ver A3 de la épica); si cambia, hay que cambiar las metas.
  - impacto: alto
- A2: Por `/j/<id>` el servidor no ve ni el nombre ni el código (van en el fragmento): la tarjeta lleva el título fijo «Frecu» y puede seguir con `Cache-Control: public, max-age=300`.
- A3: Las metas `og:image:*` van justo después de `og:image`, como pide el protocolo Open Graph para las propiedades estructuradas.
- A4: `navigator.share({url})` sin `text` es lo que deja a los chats armar la tarjeta; sin hoja del sistema se copia la misma URL.

## Criterios de aceptación

- AC1: CUANDO se pide `GET /j/<id>` ENTONCES la página trae `<title>Frecu</title>`, `og:title` «Frecu», la `og:description` fija, `og:image` `https://frecu.app/og.png` y `twitter:card` `summary_large_image`, sin el id de sala, y conserva su CSP y `Cache-Control: public, max-age=300`.
- AC2: CUANDO se pide `GET /<alias>` o `GET /j/<id>` ENTONCES `og:image` va seguida de `og:image:type` `image/png`, `og:image:width` `1200` y `og:image:height` `630`.
- AC3: CUANDO un invitado web toca «Compartir enlace» ENTONCES `navigator.share` recibe solo `{url}`: por alias, `https://join.frecu.app/<alias>#<código>` aunque ya sepa el nombre de la frecu; por el enlace largo, la URL de la página como hoy. Sin hoja del sistema, copia esa misma URL.
- AC4: CUANDO se compila el invitado web ENTONCES `cloud/guest/i18n.ts` ya no tiene `shareText` (ni en es ni en en).

## Diseño

- `withPreview` añade `og:image:type`, `og:image:width` y `og:image:height` tras `og:image`, con constantes junto a `OG_IMAGE`.
- `guestPage(request, env, aliasTitle?)` pone siempre la vista previa: con alias, su título y `no-store` como hoy; sin alias (ruta `/j/<id>`), el título «Frecu» y la caché pública de hoy. `HEAD` sigue sin cuerpo.
- `shareContent(invite, page)` devuelve la URL (`string`): por alias `${page.origin}/<alias>#<código>`, si no `page.href`. `shareLink(url, deps)` comparte `{url}` o copia la URL. Se quitan `ShareContent`, el nombre de la frecu como parámetro y `shareText`.

## Archivos

- modificar cloud/src/index.ts — `guestPage` siempre con la vista previa (título «Frecu» y caché pública en `/j/<id>`); `withPreview` con `og:image:type`, `og:image:width` y `og:image:height`
- crear cloud/test/preview.test.ts — pruebas de AC1 y AC2
- modificar cloud/guest/invite.ts — `shareContent` devuelve la URL y `shareLink` comparte `{url}`; se quita `ShareContent`
- modificar cloud/guest/i18n.ts — se quita `shareText` en es y en
- modificar cloud/guest/call.ts — «Compartir enlace» con la nueva firma, sin el nombre de la frecu
- modificar cloud/test/guest-alias.test.ts — pruebas de AC3 y AC4 en lugar de las del texto
- modificar cloud/README.md — `/j/<id>` con vista previa, las metas de la imagen y «Compartir enlace» con solo la URL

## Tareas

- [x] T1: La tarjeta Open Graph también en `/j/<id>` y la imagen con tipo y tamaño
  - files: cloud/src/index.ts, cloud/test/preview.test.ts
  - ac: AC1, AC2
  - verify: cd cloud && npm run typecheck && npm test
- [x] T2: El invitado web comparte solo la URL
  - files: cloud/guest/invite.ts, cloud/guest/i18n.ts, cloud/guest/call.ts, cloud/test/guest-alias.test.ts
  - ac: AC3, AC4
  - verify: cd cloud && npm run typecheck && npm test
- [x] T3: Documentarlo en el README del Worker
  - files: cloud/README.md
  - ac: AC1, AC2, AC3
  - verify: cd cloud && npm run typecheck && npm test && npx wrangler deploy --dry-run

## Riesgos

- R1: Hasta desplegar el Worker, `/j/<id>` sigue sin tarjeta en producción — se anota con `specty memory add` para la persona.
- R2: La épica «abrir la app desde el enlace» también toca `cloud/src/index.ts` (`ROUTES`) — aquí solo cambian `withPreview`, `guestPage` y sus constantes, lejos de `ROUTES`.

## Cierre

### Resumen

`GET /j/<id>` sirve ahora la tarjeta Open Graph: `<title>Frecu</title>`, `og:title` «Frecu», la descripción fija, `og:image` y `twitter:card`, sin el id de sala, con su CSP y `Cache-Control: public, max-age=300`. En las dos rutas (`/j/<id>` y `/<alias>`) `og:image` va seguida de `og:image:type` `image/png`, `og:image:width` `1200` y `og:image:height` `630`. El invitado web, al tocar «Compartir enlace», comparte solo `{url}` (por alias `https://<host>/<alias>#<código>` aunque sepa el nombre; por el largo, la URL de la página) o copia esa URL; `shareText` ya no existe en `cloud/guest/i18n.ts`. Verificado con `npm run typecheck`, `npm test` (15 archivos, 254 pruebas; las nuevas vistas en rojo antes del código) y `npx wrangler deploy --dry-run`. El Worker no se desplegó.

### Desviaciones

- Ninguna respecto al plan. Además, `PageLocation` perdió `host` y `invite.ts` dejó de importar `Strings`, que quedaron sin uso.

### Decisiones

- `guestPage` recibe el título del alias (`aliasTitle`); sin él usa «Frecu» y la caché pública. `HEAD` sigue sin cuerpo.
- El tipo y el tamaño de la imagen son constantes junto a `OG_IMAGE` en `cloud/src/index.ts`; si cambia `https://frecu.app/og.png`, hay que cambiarlas.
- `ShareLinkDeps.share` recibe `{url: string}`; el enlace corto se arma con `page.origin` (`https://` en producción).
- Las pruebas del texto compartido de `guest-alias.test.ts` se reemplazaron por las de AC3 y AC4, como decía la spec.

### Pendientes

- Desplegar el Worker y probar la vista previa de `/j/<id>` y del alias en WhatsApp, iMessage y Telegram (P340).
- C1 de la épica (la app comparte solo la URL).
