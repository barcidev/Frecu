---
kind: standard
epic: 20261117-compartir-solo-el-enlace-de-la-frecu-para-que
slice: C1
---

# App: «Compartir enlace» de `InviteShareLink` comparte solo la URL completa (`https://…`, corta o larga) con `shareLinkProvider` y `ShareParams(uri:)`, sin `roomName`; se quita `room.sheets.invite.internet.shareText` de `strings.i18n.json` y `strings_en.i18n.json` y se regenera slang; se ajustan `invite_short_link_test.dart` e `internet_room_ui_test.dart`

## Objetivo

Al tocar «Compartir enlace» en la hoja de invitar de una frecu por internet, la app comparte solo el enlace https completo (el corto del alias o, mientras no hay alias, el largo `/j/<id>`), sin el texto «Únete a mi frecu…», para que WhatsApp, Mensajes, Telegram y otros armen la tarjeta con la imagen de Frecu. Se quita el texto `shareText`, que ya no se usa.

## Fuera de alcance

- El Worker y el invitado web (`cloud/`, incluido `shareText` de `cloud/guest/i18n.ts`): van en C2.
- Desplegar el Worker.
- El texto bajo el botón (`join.frecu.app/<alias>`) y la etiqueta del botón: no cambian.
- Invitar en red local (QR `frecu://join?…`, NFC, Wi-Fi): no comparte enlace.
- Abrir la app desde el enlace (App Links / Universal Links) y el prototipo `docs/diseno/prototipo/enlace-corto.html` (+ `.js`).

## Supuestos

- A1: `share_plus` 13 (`share_plus_platform_interface` 7.2.0) acepta `ShareParams(uri:)`: en iOS muestra la vista previa del enlace en la hoja de compartir y en Android comparte la URL como texto; `uri` no se combina con `text`.
  - impacto: alto
- A2: Los chats arman la tarjeta de forma fiable cuando el mensaje es solo la URL con `https://` (iMessage solo así); el código va en el fragmento (`#7788` o `#c=…`), que el rastreador no recibe.
- A3: `room.sheets.invite.internet.shareText` solo lo usa `InviteShareLink`; el invitado web tiene su propia copia en `cloud/guest/i18n.ts`, que quita C2.

## Criterios de aceptación

- AC1: CUANDO la frecu por internet tiene alias y se toca «Compartir enlace» en la app ENTONCES la hoja del sistema recibe solo la URL `https://join.frecu.app/7KQ2X9#7788` (sin texto alrededor, en español y en inglés) y bajo el botón se sigue leyendo `join.frecu.app/7KQ2X9`.
- AC2: CUANDO la frecu por internet aún no tiene alias y se toca «Compartir enlace» en la app ENTONCES la hoja del sistema recibe solo la URL larga `https://join.frecu.app/j/<id>#c=7788&name=Ruta` y no se muestra enlace bajo el botón.
- AC6: CUANDO se regeneran las traducciones ENTONCES ya no existe `room.sheets.invite.internet.shareText` en la app (`strings.i18n.json`, `strings_en.i18n.json` y los `.g.dart` de slang).
  - test: manual

## Diseño

- `share_provider.dart`: el typedef `ShareText` (`Future<void> Function(String text)`) y `shareTextProvider` pasan a `ShareLink` (`Future<void> Function(Uri link)`) y `shareLinkProvider`, que llama `SharePlus.instance.share(ShareParams(uri: link))`. Se regenera `share_provider.g.dart` con `build_runner`.
- `InviteShareLink`: deja de recibir `roomName`; el botón comparte `link` tal cual (corto o largo, con `https://` y el fragmento). `CloudConfig.visibleLink` se sigue usando solo para el texto bajo el botón.
- `InviteSheet`: crea `InviteShareLink(link: link, short: short)`.
- i18n: se borra `shareText` de `room.sheets.invite.internet` en español e inglés y se regenera con `dart run slang`.
- Pruebas: los dobles de `shareTextProvider` pasan a `shareLinkProvider` y guardan `Uri`; las de la hoja comprueban la URL exacta.

## Archivos

- modificar lib/features/room/presentation/providers/share_provider.dart — `shareLinkProvider` con `ShareParams(uri:)` en vez de `shareTextProvider`
- modificar lib/features/room/presentation/providers/share_provider.g.dart — generado por build_runner
- modificar lib/features/room/presentation/widgets/invite_sheet.dart — `InviteShareLink` comparte solo `link` y deja de recibir `roomName`
- modificar lib/i18n/strings.i18n.json — quitar `room.sheets.invite.internet.shareText`
- modificar lib/i18n/strings_en.i18n.json — quitar `room.sheets.invite.internet.shareText`
- modificar lib/i18n/strings.g.dart — salida regenerada por `dart run slang`
- modificar lib/i18n/strings_es.g.dart — salida regenerada por `dart run slang`
- modificar lib/i18n/strings_en.g.dart — salida regenerada por `dart run slang`
- modificar test/features/room/presentation/invite_short_link_test.dart — la hoja comparte solo la URL corta o larga (AC1, AC2) con `shareLinkProvider`
- modificar test/features/room/presentation/internet_room_ui_test.dart — doble de `shareLinkProvider` y URL larga exacta en U2

## Tareas

- [x] T1: «Compartir enlace» comparte solo la URL completa con `shareLinkProvider`
  - files: lib/features/room/presentation/providers/share_provider.dart, lib/features/room/presentation/providers/share_provider.g.dart, lib/features/room/presentation/widgets/invite_sheet.dart, test/features/room/presentation/invite_short_link_test.dart, test/features/room/presentation/internet_room_ui_test.dart
  - ac: AC1, AC2
  - verify: flutter test test/features/room/presentation/invite_short_link_test.dart test/features/room/presentation/internet_room_ui_test.dart test/features/room/presentation/room_sheets_test.dart
- [x] T2: Quitar `shareText` de las traducciones y regenerar slang
  - files: lib/i18n/strings.i18n.json, lib/i18n/strings_en.i18n.json, lib/i18n/strings.g.dart, lib/i18n/strings_es.g.dart, lib/i18n/strings_en.g.dart
  - ac: AC6
  - verify: flutter analyze && ! grep -rn "shareText" lib

## Riesgos

- R1: Sin el texto, quien recibe el enlace no lee el nombre de la frecu en el mensaje — la tarjeta del enlace corto lo trae en `og:title`; el largo solo se usa mientras llega el alias.
- R2: Hasta desplegar el Worker de C2, `/j/<id>` no tiene tarjeta en producción — queda anotado en la memoria de Specty, junto con probar en WhatsApp en un teléfono real.

## Cierre

### Resumen

«Compartir enlace» de la hoja de invitar de una frecu por internet ya comparte solo el enlace https completo: el corto del alias (`https://join.frecu.app/7KQ2X9#7788`) o, sin alias, el largo (`https://join.frecu.app/j/<id>#c=7788&name=Ruta`), sin el texto «Únete a mi frecu…». `shareTextProvider` pasó a `shareLinkProvider`, que llama `SharePlus.instance.share(ShareParams(uri: link))`, e `InviteShareLink` dejó de recibir `roomName`; bajo el botón se sigue leyendo `join.frecu.app/<alias>`. Se quitó `room.sheets.invite.internet.shareText` de `strings.i18n.json` y `strings_en.i18n.json` y se regeneró slang. Las pruebas de la hoja (AC1 en español e inglés, AC2) y U2 de `internet_room_ui_test.dart` comprueban la URL exacta; AC6 se comprobó con `! grep -rn "shareText" lib` y `flutter analyze` sin avisos.

### Desviaciones

- Se regeneró también `lib/features/room/presentation/providers/room_provider.g.dart`: solo cambia el hash de `roomNotifier`, que ya estaba desfasado en develop y que la comprobación `generated` de Specty pedía regenerar.
- `dart format` reacomodó una línea larga de `internet_room_ui_test.dart` (el `find.textContaining` del aviso de red sin internet), que ya estaba sin formatear.
- En `invite_short_link_test.dart` se añadieron las cabeceras de AC1 y AC2 y la de AC5 (del enlace corto) dejó de describir el texto compartido, que ya no existe; las pruebas de AC5 sobre el alias en el estado de la frecu no cambian.

### Decisiones

- El doble de `shareLinkProvider` guarda `Uri` y las pruebas comparan `toString()` con la URL exacta, para que fallen si vuelve a aparecer texto alrededor o cambia el fragmento.
- `CloudConfig.visibleLink` se queda: lo usa el texto bajo el botón.

### Pendientes

- Comprobar en un teléfono real que WhatsApp (y Mensajes/Telegram) arma la tarjeta con la imagen de Frecu, con el enlace corto y con el largo (este, tras desplegar el Worker de C2) — anotado en la memoria de Specty (P337).
- El Worker y el invitado web (`cloud/`) van en C2 de la épica.
