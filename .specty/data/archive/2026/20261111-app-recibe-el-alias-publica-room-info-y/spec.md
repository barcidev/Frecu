---
kind: standard
epic: 20261111-enlace-corto-de-la-frecu-por-internet
slice: C2
---

# App: recibe el alias, publica `room_info` y comparte y muestra `join.frecu.app/<alias>#<código>`

## Objetivo

El anfitrión de una frecu por internet recibe del Worker el alias de 6 caracteres, le publica el nombre y la nota de la frecu, y la hoja de invitar comparte y muestra el enlace corto `join.frecu.app/<alias>#<código>` en vez del largo `/j/<id>#c=…`. Sin alias (Worker anterior o antes de que llegue) todo sigue como hoy.

## Fuera de alcance

- El QR de la app (`frecu://join?…`): no cambia.
- El Worker (`cloud/`) y la landing (`web/`): ya están en C1 o van en C3 y C4.
- Que el invitado de la app conozca el alias: solo el anfitrión lo recibe; quien invita desde un teléfono invitado sigue con el enlace largo.
- Volver a mandar `room_info` si cambia el nombre de la frecu: la app no tiene cómo renombrarla.
- Desplegar el Worker o publicar la app.

## Supuestos

- A1: El Worker manda `{"t":"alias","alias":"7KQ2X9"}` al anfitrión al conectar (y al reconectar o tras un traspaso, el mismo), y acepta `{"t":"room_info","name":…,"n":…}` en cualquier momento, como dicen `cloud/README.md`, `docs/protocolo.md` y los fixtures `cloud/test/fixtures/protocolo/alias.json` y `room_info.json`.
  - impacto: alto
- A2: El servidor de señalización del anfitrión ya tiene el nombre y la nota de la frecu cuando se abre el relé, al crearla y al tomarla en un traspaso, así que `room_info` se arma con ellos.
- A3: El texto `room.sheets.invite.internet.shareText` ya es «Únete a mi frecu «$name» en Frecu: $link» (y «Join my frecu “$name” on Frecu: $link»): basta con pasarle el enlace sin `https://`.
- A4: El alias es solo de este teléfono y de esta sesión: no viaja en el JSON de `Room`.

## Criterios de aceptación

- AC5: CUANDO la app comparte o muestra el enlace de una frecu por internet que ya tiene alias ENTONCES usa `https://join.frecu.app/<alias>#<código>`. El texto compartido es «Únete a mi frecu «<nombre>» en Frecu: join.frecu.app/<alias>#<código>» (y su versión en inglés), y bajo «Compartir enlace» se lee `join.frecu.app/<alias>`. Para eso, el relé del anfitrión guarda el alias que manda el Worker en el estado de la frecu y le publica `room_info` con el nombre y la nota al conectar y al reconectar. Sin alias todavía, la app usa el enlace largo de hoy y no muestra enlace.

## Diseño

- **`CloudConfig`:** `shortInviteLink(alias, code)` → `<base>/<alias>#<código>` (con la base `https://join.frecu.app`, `https://join.frecu.app/7KQ2X9#4827`), y `isAlias(text)` con el alfabeto `23456789ABCDEFGHJKMNPQRSTUVWXYZ`.
- **`CloudRelayDataSource`:**
  - Lee el sobre `alias` (sin `c`) antes de los sobres de invitados; si el alias es válido lo guarda (`alias`) y lo avisa por `aliasChanges`. Al parar el relé lo olvida.
  - `roomInfo`: función que da el nombre y la nota de la frecu. Al conectar y al reconectar, el relé manda `{"t":"room_info","name":…,"n":…}` (sin `name` vacío ni `n` nulo).
- **Dominio:** interfaz `RoomAliasSource` con `watchAlias()` (aparte de `RoomRepository`, como `RoomHandover`, para no tocar los dobles de prueba). `Room` gana `alias` (fuera del JSON).
- **`RoomRepositoryImpl`:** implementa `RoomAliasSource` con el alias del relé, le da `roomInfo` con el nombre y la nota de su servidor y pone el alias del relé en la `Room` del `welcome`.
- **`RoomNotifier`:** al tener frecu, si el repositorio es `RoomAliasSource`, sigue `watchAlias()` y copia el alias en el estado de la frecu por internet; deja de seguirlo al salir.
- **`InviteSheet`:** con alias (el de la frecu activa si es la misma), el enlace es el corto: `InviteShareLink` comparte el texto con el enlace sin `https://` y muestra bajo el botón el icono de enlace y `join.frecu.app/<alias>` en mono (`.share-link` del prototipo). Sin alias, el enlace largo y sin texto bajo el botón, como hoy.

## Archivos

- modificar lib/core/constants/cloud_config.dart — `shortInviteLink` e `isAlias`
- modificar lib/features/room/data/datasources/cloud_relay_datasource.dart — leer `alias` y mandar `room_info` al conectar
- crear lib/features/room/domain/repositories/room_alias_source.dart — interfaz `RoomAliasSource`
- modificar lib/features/room/domain/entities/room.dart — campo `alias` fuera del JSON
- modificar lib/features/room/domain/entities/room.freezed.dart — generado por build_runner
- modificar lib/features/room/data/repositories/room_repository_impl.dart — implementar `RoomAliasSource` y dar `roomInfo` al relé
- modificar lib/features/room/data/repositories/room_repository_messages.dart — el alias en la `Room` del `welcome`
- modificar lib/features/room/presentation/providers/room_provider.dart — seguir el alias en el estado de la frecu
- modificar lib/features/room/presentation/widgets/invite_sheet.dart — enlace corto al compartir y bajo el botón
- crear test/core/constants/cloud_short_link_test.dart — pruebas AC5 de `shortInviteLink`
- crear test/features/room/data/room_alias_test.dart — pruebas AC5 de recibir `alias` (con el fixture) y mandar `room_info`
- crear test/features/room/presentation/invite_short_link_test.dart — pruebas AC5 de la hoja con y sin alias

## Tareas

- [x] T1: `CloudConfig.shortInviteLink` e `isAlias`
  - files: lib/core/constants/cloud_config.dart, test/core/constants/cloud_short_link_test.dart
  - ac: AC5
  - verify: flutter test test/core/constants/cloud_short_link_test.dart test/core/constants/cloud_config_test.dart
- [x] T2: El relé recibe el alias y publica `room_info`, y el repositorio lo expone en la frecu
  - files: lib/features/room/data/datasources/cloud_relay_datasource.dart, lib/features/room/domain/repositories/room_alias_source.dart, lib/features/room/domain/entities/room.dart, lib/features/room/domain/entities/room.freezed.dart, lib/features/room/data/repositories/room_repository_impl.dart, lib/features/room/data/repositories/room_repository_messages.dart, test/features/room/data/room_alias_test.dart
  - ac: AC5
  - verify: flutter test test/features/room/data/room_alias_test.dart test/features/room/data/protocol_contract_test.dart test/features/room/data/cloud_relay_outranked_test.dart test/features/room/data/internet_room_test.dart test/features/room/data/internet_handover_test.dart
- [x] T3: La frecu sigue el alias y la hoja de invitar comparte y muestra el enlace corto
  - files: lib/features/room/presentation/providers/room_provider.dart, lib/features/room/presentation/widgets/invite_sheet.dart, test/features/room/presentation/invite_short_link_test.dart
  - ac: AC5
  - verify: flutter test test/features/room/presentation/invite_short_link_test.dart test/features/room/presentation/internet_room_ui_test.dart test/features/room/presentation/room_sheets_test.dart
- [x] T4: Llaves en el `if` de `_link` de la hoja de invitar (aviso `curly_braces_in_flow_control_structures`)
  - files: lib/features/room/presentation/widgets/invite_sheet.dart
  - ac: —
  - verify: flutter analyze lib/features/room/presentation/widgets/invite_sheet.dart
  - type: refactor

## Riesgos

- R1: El alias puede llegar entre el `welcome` y que el estado tenga la frecu — `createRoom` toma también el alias que el repositorio ya tenga, y el seguimiento lo copia cuando llega después.
- R2: Un traspaso por internet reinicia el relé y el alias vuelve a nulo hasta que el Worker lo manda otra vez — mientras tanto la hoja usa el enlace largo, que sigue sirviendo.

## Cierre

### Resumen

El relé del anfitrión (`CloudRelayDataSource`) lee el sobre `alias` del Worker (validado con `CloudConfig.isAlias`), lo expone y lo olvida al parar, y publica `room_info` con el nombre y la nota del servidor al conectar y al reconectar (también tras tomar la frecu). `RoomRepositoryImpl` implementa la nueva interfaz `RoomAliasSource`, `Room` gana `alias` (fuera del JSON) y `RoomNotifier` lo sigue mientras dura la frecu por internet. La hoja de invitar comparte «Únete a mi frecu «<nombre>» en Frecu: join.frecu.app/<alias>#<código>» y muestra `join.frecu.app/<alias>` bajo «Compartir enlace»; sin alias, el enlace largo y nada bajo el botón. Verificado con `flutter analyze` sin avisos y `flutter test` completo (1431 pruebas).

### Desviaciones

- No hizo falta tocar `strings.i18n.json` ni `strings_en.i18n.json`: `shareText` ya era «Únete a mi frecu «$name» en Frecu: $link» y su versión en inglés; basta con pasarle el enlace sin `https://`.
- `CloudConfig` ganó también `visibleLink(uri)` (el enlace sin `https://`), usado al compartir y bajo el botón.
- `RoomAliasSource` tiene además el getter `alias` (el lint `one_member_abstracts` pedía más de un miembro).
- T4 (refactor) añadió llaves a un `if` de `_link` que `flutter analyze` marcaba.

### Decisiones

- El alias del relé no viaja en el JSON de `Room`: es del teléfono anfitrión y de esta sesión.
- La hoja de invitar toma el alias de la frecu activa si es la misma frecu, así el enlace corto aparece aunque el alias llegue con la hoja abierta.
- `room_info` omite `name` vacío y `n` nulo; el Worker trata ambos como opcionales.
- Un alias mal formado se ignora y la app sigue con el enlace largo.

### Pendientes

- Probar en teléfonos reales con el Worker desplegado (C1): que llegue el alias, que el enlace corto se comparta y abra la frecu (depende también de C3).
- Solo el anfitrión conoce el alias: quien invita desde un teléfono invitado sigue compartiendo el enlace largo.
- `invite_sheet.dart` (651 líneas), `room_repository_impl.dart` (392) y `room_provider.dart` (334) pasan el aviso de tamaño de Specty; ya eran grandes antes de este cambio.
