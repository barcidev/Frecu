---
kind: standard
epic: 20261117-abrir-la-app-al-tocar-el-enlace-de-la-frecu-si
slice: C3
---

# Resolver el enlace https en la invitación `frecu://join` (caso de uso, alias por `/a/<alias>` y `CloudConfig`)

## Objetivo

La app aprende a convertir el enlace https de una frecu (`join.frecu.app/j/<id>#c=…` o el corto `join.frecu.app/7KQ2X9#4827`) en la invitación `frecu://join?…` que ya abre la tarjeta «Frecu encontrada». El enlace largo se lee sin red. El corto pide al punto de encuentro el id, el nombre y la nota del alias, sin mandarle el código. Si no se puede, el fallo dice por qué (fuera del aire, sin internet o enlace sin código), para que el inicio (C4) avise.

## Fuera de alcance

- Conectar el caso de uso al inicio (`LobbyPage._onLink`), los providers (`resolve_invite_link_provider.dart`), el filtro de `InviteLinksDataSource` y los textos del toast: son de C4.
- El Worker, el manifiesto de Android y los entitlements de iOS: son de C1 y C2.
- Que el escáner QR lea enlaces https: sigue leyendo `frecu://join`.

## Supuestos

- A1: `GET /a/<ALIAS>` responde `200` con `{"room":"<32 hex>","name"?:…,"n"?:<0–23>}` si la frecu está al aire, y `404` si el alias está libre (`cloud/src/index.ts`, `aliasInfo`). Nunca recibe el código.
  - impacto: alto
- A2: El fragmento llega codificado en `Uri.fragment` y se lee con `Uri.splitQueryString`, como el invitado web (`cloud/guest/invite.ts`, `parseLink`). En el enlace corto, el código es lo que va antes del primer `&` si son solo dígitos; si no, el valor de `c=`.
- A3: Un id de frecu por internet son 32 hex (`CloudConfig.isRoomId`) y un alias, 6 caracteres de `CloudConfig.isAlias`; el alias se acepta en minúsculas y se pasa a mayúsculas. Un `/` final en la ruta no cambia nada.
- A4: La invitación que sale es la de una frecu solo por internet: `host` vacío, `port` 0, `roomId` e `internetId` iguales al id, y la arma `BuildInviteQr.buildUri` (`frecu://join?r=<id>&c=…[&n=…][&name=…]&x=<id>`), que `ParseInviteFromQr` ya lee.
- A5: `isOwnLink` compara solo el esquema (`http` o `https`) y el host, sin mayúsculas ni puerto; C4 lo usa para dejar pasar los enlaces del punto de encuentro.

## Criterios de aceptación

- AC1: CUANDO `ResolveInviteLink` recibe el enlace largo `https://<host>/j/<id>#c=<código>&n=<semitono>&name=<nombre>` ENTONCES devuelve `frecu://join?r=<id>&c=<código>&n=<semitono>&name=<nombre>&x=<id>`, sin consultar el punto de encuentro. Una nota inválida o un nombre vacío se omiten.
- AC2: CUANDO recibe el enlace corto `https://<host>/<alias>#<código>` (también con `#c=<código>`, con `#<código>&…` o con el alias en minúsculas) ENTONCES `InviteAliasDataSource` pide `GET /a/<ALIAS>` al punto de encuentro, sin el código en la ruta ni en la consulta. El caso de uso devuelve la invitación con el id que da el Worker (`r` y `x`), su nombre y su nota, y el código del fragmento.
- AC3: CUANDO el punto de encuentro responde `404` o algo que no es una frecu (JSON inválido o sin `room` de 32 hex) ENTONCES falla con `Failure.hostUnreachable()`. CUANDO no hay conexión, responde otro estado, no responde en el tiempo de espera (5 s) o la app no tiene punto de encuentro ENTONCES falla con `Failure.network()`.
- AC4: CUANDO al enlace https le falta el código, su id o su alias no son válidos, o su ruta no es `/j/<id>` ni `/<alias>` ENTONCES falla con `Failure.invalidAccessCode()` sin consultar la red.
- AC5: CUANDO recibe `frecu://join?…` ENTONCES lo devuelve tal cual, sin consultar la red.
- AC6: CUANDO se pide `CloudConfig.aliasInfo('7KQ2X9')` ENTONCES da `<base>/a/7KQ2X9`. `CloudConfig.isOwnLink(uri)` es verdadero solo para `http(s)` del mismo host que el punto de encuentro, sin importar mayúsculas, y falso para otro host, otro esquema o sin punto de encuentro.

## Diseño

- **`CloudConfig`** (`lib/core/constants/cloud_config.dart`):
  - `Uri aliasInfo(String alias)` → `<base>/a/<alias>`.
  - `bool isOwnLink(Uri uri)` → `isEnabled`, esquema `http` o `https` y `uri.host` igual al del punto de encuentro (sin mayúsculas).
- **Contrato de dominio** `InviteAliasLookup` (`lib/features/lobby/domain/repositories/invite_alias_lookup.dart`), `abstract interface class` como `QrImagePicker`:
  - `Future<Result<RoomInvite>> resolve({required String alias, required String accessCode})`.
  - El alias llega ya en mayúsculas y válido. El código solo va en la invitación devuelta.
- **`InviteAliasDataSource implements InviteAliasLookup`** (`lib/features/lobby/data/datasources/invite_alias_datasource.dart`), como `TurnCredentialsDataSource`:
  - Constructor `({CloudConfig config = CloudConfig.fromEnvironment, Duration timeout = const Duration(seconds: 5), HttpClient Function()? httpClientFactory})`.
  - Sin punto de encuentro: `Failure.network()` sin pedir nada.
  - `GET config.aliasInfo(alias)` con la espera en la conexión, la respuesta y el cuerpo; cierra el cliente con `force: true` en `finally`.
  - `404` → `Failure.hostUnreachable()`. `200` → lee `{room, name?, n?}`; si no es un mapa o `room` no cumple `CloudConfig.isRoomId`, `Failure.hostUnreachable()`. Otro estado o cualquier excepción (red, espera, `HttpException`) → `Failure.network()`, con `AppLogger.w`.
  - Invitación: `RoomInvite(host: '', port: 0, roomId: room, accessCode: accessCode, note: RoomNote.tryFromSemitone(n), name: nombre recortado o nulo, internetId: room)`.
- **Caso de uso** `ResolveInviteLink implements UseCase<String, Uri>` (`lib/features/lobby/domain/usecases/resolve_invite_link.dart`), Dart puro:
  - `const ResolveInviteLink(this._lookup)`; `name` = `'ResolveInviteLink'`.
  - Esquema `frecu` → `Result.success(uri.toString())`.
  - Otro esquema que no sea `http` o `https` → `Failure.invalidAccessCode()`.
  - Segmentos de la ruta sin vacíos. `['j', id]` → id en minúsculas; con `CloudConfig.isRoomId` y `c` no vacío en el fragmento, arma la invitación por internet con `n` (`RoomNote.tryFromSemitone`) y `name` (recortado), sin red.
  - `[alias]` → en mayúsculas; con `CloudConfig.isAlias` y un código en el fragmento (A2), llama a `InviteAliasLookup.resolve` y pasa su fallo tal cual.
  - Lo demás, o un fragmento mal codificado → `Failure.invalidAccessCode()`.
  - La URI sale de `const BuildInviteQr().buildUri(invite)`.

## Archivos

- modificar lib/core/constants/cloud_config.dart — `aliasInfo(alias)` y `isOwnLink(uri)`
- crear lib/features/lobby/domain/repositories/invite_alias_lookup.dart — contrato `InviteAliasLookup.resolve({alias, accessCode})`
- crear lib/features/lobby/data/datasources/invite_alias_datasource.dart — `GET /a/<alias>` con `HttpClient` y espera de 5 s; arma la invitación por internet
- crear lib/features/lobby/domain/usecases/resolve_invite_link.dart — caso de uso `ResolveInviteLink`: enlace https o `frecu://` → invitación `frecu://join`
- crear test/core/constants/cloud_config_links_test.dart — pruebas de `aliasInfo` e `isOwnLink`
- crear test/features/lobby/data/invite_alias_datasource_test.dart — pruebas contra un servidor HTTP local: `200`, `404`, respuesta que no es una frecu, otro estado, sin servidor, sin respuesta a tiempo y sin punto de encuentro
- crear test/features/lobby/domain/resolve_invite_link_test.dart — pruebas del caso de uso con un `InviteAliasLookup` falso

## Tareas

- [x] T1: `CloudConfig.aliasInfo` e `isOwnLink`
  - files: lib/core/constants/cloud_config.dart, test/core/constants/cloud_config_links_test.dart
  - ac: AC6
  - verify: flutter test test/core/constants/cloud_config_links_test.dart test/core/constants/cloud_config_test.dart
- [x] T2: Contrato `InviteAliasLookup` e `InviteAliasDataSource` (`GET /a/<alias>`)
  - files: lib/features/lobby/domain/repositories/invite_alias_lookup.dart, lib/features/lobby/data/datasources/invite_alias_datasource.dart, test/features/lobby/data/invite_alias_datasource_test.dart
  - ac: AC2, AC3
  - verify: flutter test test/features/lobby/data/invite_alias_datasource_test.dart
- [x] T3: Caso de uso `ResolveInviteLink`
  - files: lib/features/lobby/domain/usecases/resolve_invite_link.dart, test/features/lobby/domain/resolve_invite_link_test.dart
  - ac: AC1, AC2, AC3, AC4, AC5
  - verify: flutter test test/features/lobby/domain/resolve_invite_link_test.dart test/features/room/domain/invite_qr_internet_test.dart && flutter analyze

## Riesgos

- R1: Un enlace corto de un alias recién liberado y reasignado abriría otra frecu. Mitigación: el código del fragmento no le sirve en la otra; el invitado web tiene el mismo límite.
- R2: Una respuesta de `/a/<alias>` que tarde deja al inicio esperando hasta 5 s. Mitigación: la espera es la de `TurnCredentialsDataSource`, y C4 vuelve a comprobar la frecu activa al terminar.

## Cierre

### Resumen

`CloudConfig` suma `aliasInfo` (`<base>/a/<alias>`) e `isOwnLink`. `InviteAliasDataSource` pide `GET /a/<alias>` sin el código y arma la invitación por internet. `ResolveInviteLink` convierte el enlace largo, el corto o `frecu://` en la invitación `frecu://join?…`, con los fallos que C4 mostrará.

### Desviaciones

- `InviteAliasLookup` suma `bool get isAvailable` (si hay punto de encuentro): con un solo miembro, el analizador pedía `one_member_abstracts` y Specty no admite `// ignore:`.

### Decisiones

- El filtro de `InviteLinksDataSource`, los providers, `LobbyPage._onLink` y los textos quedan para C4, que usará `isOwnLink` y `ResolveInviteLink`.
- El caso de uso no compara el host: lo filtra `InviteLinksDataSource` (C4). El id del enlace largo se acepta en mayúsculas y se pasa a minúsculas.
- `InviteAliasDataSource` responde `Failure.network()` sin mensaje, para que C4 lo compare tal cual.

### Pendientes

- Ninguno de este corte; C4 lo conecta al inicio.
