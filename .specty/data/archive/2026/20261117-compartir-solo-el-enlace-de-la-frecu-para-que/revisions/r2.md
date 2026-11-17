---
kind: epic
---

# Compartir solo el enlace de la frecu para que salga su vista previa

## Objetivo

Al tocar «Compartir enlace» (en la app y en el invitado web) se comparte solo el enlace https de la frecu, sin el texto «Únete a mi frecu…», para que WhatsApp, Mensajes, Telegram y otros armen la tarjeta con la imagen de Frecu. El enlace largo `/j/<id>`, que se comparte cuando la frecu aún no tiene alias, también sirve las metas Open Graph, así la tarjeta sale con cualquiera de los dos.

## Fuera de alcance

- Desplegar el Worker: lo hace la persona; queda anotado en la memoria de Specty.
- El enlace corto con alias y su vista previa con el nombre y la nota: ya existen y no cambian.
- El prototipo sin especificar `docs/diseno/prototipo/enlace-corto.html` (+ `.js`): ni se incluye ni se descarta.
- Abrir la app desde el enlace (App Links / Universal Links, `.well-known`): es otro cambio.
- Cambiar la imagen `https://frecu.app/og.png` o la landing `web/`.
- Invitar en red local (QR, NFC, Wi-Fi), que no comparte enlace.

## Supuestos

- A1: Los chats arman la tarjeta de forma fiable cuando el mensaje es la URL sola y con `https://` (iMessage solo la arma así); por eso el enlace viaja completo, con `https://` y con el código en el fragmento (`#4827` o `#c=…`), que el rastreador nunca recibe.
- A2: `share_plus` 13 con `ShareParams(uri:)` muestra en iOS la vista previa en la propia hoja de compartir y en Android comparte la URL como texto; `uri` no se combina con `text`.
- A3: `https://frecu.app/og.png` está publicada: el 2026-11-17 respondió 200, `image/png`, 1200×630 y 140 KB (bajo el tope de ~300 KB de WhatsApp).
  - impacto: alto
- A4: Por `/j/<id>` el servidor no ve ni el nombre ni el código (van en el fragmento), así que su vista previa lleva el título fijo «Frecu» y puede seguir en caché pública.
- A5: En producción `GET /<alias>` ya sirve las metas Open Graph y `GET /j/<id>` no sirve ninguna (comprobado el 2026-11-17).

## Criterios de aceptación

- AC1: CUANDO la frecu por internet tiene alias y se toca «Compartir enlace» en la app ENTONCES la hoja del sistema recibe solo la URL `https://join.frecu.app/7KQ2X9#7788` (sin texto alrededor, en español y en inglés) y bajo el botón se sigue leyendo `join.frecu.app/7KQ2X9`.
- AC2: CUANDO la frecu por internet aún no tiene alias y se toca «Compartir enlace» en la app ENTONCES la hoja del sistema recibe solo la URL larga `https://join.frecu.app/j/<id>#c=7788&name=Ruta` y no se muestra enlace bajo el botón.
- AC3: CUANDO se pide `GET /j/<id>` ENTONCES la página trae `<title>Frecu</title>`, `og:title` «Frecu», la `og:description` fija, `og:image` `https://frecu.app/og.png` y `twitter:card` `summary_large_image`, sin el id de sala, y conserva su CSP y `Cache-Control: public, max-age=300`.
- AC4: CUANDO se pide `GET /<alias>` o `GET /j/<id>` ENTONCES `og:image` va con `og:image:type` `image/png`, `og:image:width` `1200` y `og:image:height` `630`.
- AC5: CUANDO un invitado web toca «Compartir enlace» ENTONCES `navigator.share` recibe solo `{url}`: por alias, `https://join.frecu.app/<alias>#<código>` aunque ya sepa el nombre de la frecu; por el enlace largo, la URL de la página como hoy. Sin hoja del sistema, copia esa misma URL.
- AC6: CUANDO se regeneran las traducciones ENTONCES ya no existe `room.sheets.invite.internet.shareText` en la app (es, en y `.g.dart`) ni `shareText` en `cloud/guest/i18n.ts`.

## Diseño

- App: `shareTextProvider` (`String`) pasa a `shareLinkProvider` (`Future<void> Function(Uri link)`), que llama `SharePlus.instance.share(ShareParams(uri: link))`. `InviteShareLink` comparte `link` tal cual (corto o largo) y deja de recibir `roomName`. `CloudConfig.visibleLink` se sigue usando solo para el texto bajo el botón.
- Worker: `guestPage` pone siempre la vista previa; sin alias (ruta `/j/<id>`) con el título «Frecu» y la caché pública de hoy, con alias con su título y `no-store` como hoy. `withPreview` añade `og:image:type`, `og:image:width` y `og:image:height`.
- Invitado web: `shareContent(invite, page)` devuelve una URL (`string`); `shareLink(url, deps)` comparte `{url}` o copia la URL. Se quitan `ShareContent` y `shareText`.

## Cortes

- C1: App: «Compartir enlace» de `InviteShareLink` comparte solo la URL completa (`https://…`, corta o larga) con `shareLinkProvider` y `ShareParams(uri:)`, sin `roomName`; se quita `room.sheets.invite.internet.shareText` de `strings.i18n.json` y `strings_en.i18n.json` y se regenera slang; se ajustan `invite_short_link_test.dart` e `internet_room_ui_test.dart`
  - ac: AC1, AC2, AC6
- C2: Worker e invitado web: `guestPage` sirve la tarjeta Open Graph también en `/j/<id>` (título «Frecu», caché pública) y `withPreview` añade `og:image:type`, `og:image:width` y `og:image:height` (prueba en `cloud/test/preview.test.ts`); `shareContent`/`shareLink` de `cloud/guest/invite.ts` comparten solo `{url}`, se quita `shareText` de `cloud/guest/i18n.ts` y se ajusta `call.ts` y `guest-alias.test.ts`; se documenta en `cloud/README.md`. Desplegar el Worker queda para la persona
  - ac: AC3, AC4, AC5, AC6

## Riesgos

- R1: Sin el texto, quien recibe el enlace no lee el nombre de la frecu en el mensaje — la tarjeta del enlace corto ya lo muestra en `og:title` («Ruta del domingo · Mi₅»); el largo solo se usa mientras llega el alias.
- R2: Hasta desplegar el Worker, `/j/<id>` sigue sin tarjeta en producción — queda anotado con `specty memory add` para la persona.
- R3: Los chats guardan en caché la vista previa de una URL — la del alias ya va con `no-store`; la de `/j/<id>` es fija y no cambia por frecu.

## Cierre

### Resumen

«Compartir enlace» comparte ahora solo el enlace https de la frecu, sin el texto «Únete a mi frecu…», en la app y en el invitado web, para que los chats armen la tarjeta con la imagen de Frecu. C1 (app): `shareLinkProvider` con `ShareParams(uri:)` comparte el enlace corto (`https://join.frecu.app/<alias>#<código>`) o el largo (`https://join.frecu.app/j/<id>#c=…`), y se quitó `room.sheets.invite.internet.shareText`; verificación completa `flutter analyze && flutter test` en verde. C2 (Worker e invitado web): `GET /j/<id>` sirve la tarjeta Open Graph «Frecu» con caché pública, las dos rutas añaden `og:image:type`, `og:image:width` y `og:image:height`, y el invitado web comparte solo `{url}`; `npm run typecheck`, `npm test` (254 pruebas) y `wrangler deploy --dry-run` en verde. Los dos cortes están fusionados en develop; el Worker no se desplegó.

### Desviaciones

- El plan inicial era un solo cambio con 4 tareas; `propose` lo rechazó por tocar 3 módulos (`lib/features/room`, `lib/i18n`, `cloud`) y se pasó a épica de 2 cortes.
- C1 regeneró también `room_provider.g.dart`, cuyo hash ya estaba desfasado en develop.
- C2 quitó `host` de `PageLocation` y el import de `Strings` en `cloud/guest/invite.ts`, que quedaron sin uso.

### Decisiones

- El enlace viaja completo, con `https://`, y solo: así iMessage, WhatsApp y Telegram lo detectan y arman la tarjeta; `CloudConfig.visibleLink` queda solo para el texto bajo el botón.
- Por `/j/<id>` la tarjeta lleva el título fijo «Frecu», porque el nombre y el código van en el fragmento que el servidor no ve.
- El tipo y el tamaño de la imagen son constantes junto a `OG_IMAGE`; si cambia `https://frecu.app/og.png`, hay que cambiarlas.
- El prototipo `docs/diseno/prototipo/enlace-corto.*` quedó fuera: ni se incluyó ni se descartó.

### Pendientes

- Desplegar el Worker para que `/j/<id>` sirva la tarjeta y el invitado web comparta solo la URL (P340).
- Probar en teléfonos reales la tarjeta en WhatsApp, Mensajes y Telegram con el enlace corto y con el largo (P337, P340).
