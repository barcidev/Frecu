---
kind: standard
epic: 20261203-auditoria-v1-correcciones
slice: C7
---

# Cliente cloud con Authorization Bearer, secretos por heredero y orden seguro en _takeOver

## Objetivo

Alinear la app Flutter con el protocolo endurecido de `frecu-cloud` (`C1`, resuelve `P492`): mover el secreto de anfitrion fuera de la query string hacia la cabecera `Authorization: Bearer <secret>` (`SEC-010`), enviar `X-Frecu-App-Version` (`FUNC-003`), dejar de difundir el `hostSecret` maestro en `room_state` entregando un secreto de relevo individual a cada heredero no web y registrando sus hashes SHA-256 mediante `successors`/`handover` (`SEC-002`), conectar el loopback del nuevo anfitrion antes de abrir el rele en `_takeOver` (`SEC-008`) y construir `_yieldUri` de forma segura para IPv6 (`SEC-013`).

## Fuera de alcance

- Cambios en `frecu-cloud` (ya cerrados en `C1`).
- Documentacion operativa y de protocolo (se actualiza en `C5`).

## Supuestos

- A1: `RoomSuccession.hostSecret` se reutiliza sin cambiar su esquema JSON: el anfitrion recibe su secreto maestro, cada invitado no web recibe exclusivamente su propio secreto de relevo aleatorio (128 bits hex, distinto al maestro y al de los demas invitados), y cada invitado web recibe `null`.
- A2: En `CloudRelayDataSource.isOutranked` se conserva `409` para respetar `cloud_relay_outranked_test.dart`; los servidores falsos de las pruebas de traspaso por internet (`_FakeCloud`) se actualizan para autenticar mediante `Authorization: Bearer <secret>` y aceptar hashes registrados por `successors` y `handover`, igual que `cloud/src/room.ts`.

## Criterios de aceptación

- AC1: CUANDO el anfitrion abre `/rooms/<id>/host` (`CloudConfig.hostSocket`, `InternetHandover`, `CloudRelayDataSource`) ENTONCES la URI nunca contiene `?secret=`, el secreto viaja en la cabecera `Authorization: Bearer <secret>` y se incluye la cabecera `X-Frecu-App-Version`.
- AC2: CUANDO un invitado de la app (no web) entra a una frecu por internet ENTONCES recibe en `room_state.state.hostSecret` un secreto de relevo individual de 32 hex distinto al `hostSecret` maestro y distinto al de otros invitados, el servidor notifica los hashes SHA-256 vigentes (`onSuccessorHashesChanged` -> `{"t":"successors","hashes":[...]}`), y los invitados web reciben `hostSecret: null`.
- AC3: CUANDO el anfitrion cede la frecu voluntariamente (`handOver(to)`) ENTONCES notifica `onAuthorizeHandover(nextTerm, nextHash)` (`{"t":"handover","nextTerm":...,"nextHash":...}`) antes de emitir `host_handover`, y el heredero toma la sala por internet con su propio secreto de relevo en `Authorization: Bearer`.
- AC4: CUANDO un sucesor ejecuta `_takeOver` en una frecu por internet ENTONCES conecta por loopback (`127.0.0.1`) y ocupa su asiento de anfitrion (`_join`) antes de llamar a `InternetHandover.openRelay`, anunciando el traspaso solo si `openRelay` tiene exito y desconectando loopback si `openRelay` falla; `_yieldUri` construye la URI local con `Uri(scheme: 'ws', host: rival.address, port: rival.port)`.

## Diseño

- `CloudConfig.hostSocket(String roomId)` devuelve `/rooms/$roomId/host` sin query `secret`; `CloudConfig.hostAuthHeaders(String secret, {String appVersion = '1.0.0'})` devuelve `{'Authorization': 'Bearer $secret', 'X-Frecu-App-Version': appVersion}`.
- `InternetHandover`: `hostSocket(config, internetId, term)` solo incluye `{'term': '$term'}` y `openRelay` pasa `headers: CloudConfig.hostAuthHeaders(secret)` a `relay.start(...)`.
- `CloudRelayDataSource`: acepta `{Map<String, dynamic>? headers}` en `start(...)` pasandolos a `IOWebSocketChannel.connect(uri, headers: headers, pingInterval: pingInterval)`; expone `publishSuccessors(List<String> hashes)` (cacheado y reenviado en reconexion tras `_publishRoomInfo`) y `authorizeHandover({required int nextTerm, required String nextHash})`.
- `SuccessionLedger`: mantiene `Map<String, String> _heirSecrets` (32 hex con `Random.secure()` para cada miembro no anfitrion cuando `_hostSecret != null`), limpia al salir (`remove`/`clear`), expone `secretFor(String peerId)`, `hashFor(String peerId)` y `successorHashes` usando `sha256` de `package:crypto`.
- `SignalingServerDataSource` y `signaling_server_routing.dart`: callbacks `onSuccessorHashesChanged` y `onAuthorizeHandover`; `_broadcastSuccession` envia a cada participante su `hostSecret` correspondiente y publica `successorHashes`; `handOver(to)` invoca `onAuthorizeHandover` antes de emitir `host_handover`.
- `RoomRepositoryImpl`: conecta `onSuccessorHashesChanged` y `onAuthorizeHandover` en `_wireDataSources()` y pasa `headers` Bearer en `createRoom`.
- `room_repository_takeover.dart`: en `_takeOver`, conecta loopback y completa `_join` (ocupando el asiento `isHost`) antes de `InternetHandover.openRelay`, anuncia `_takeover.announce(you: true, ...)` despues de `openRelay`, desconecta loopback en `_joinAsGuestIfRefused`/`_resumeIfUnreachable`, y usa `Uri(scheme: 'ws', host: rival.address, port: rival.port)` en `_yieldUri`.

## Archivos

- modificar lib/core/constants/cloud_config.dart — quitar `secret` de query string en `hostSocket` y agregar helper `hostAuthHeaders`
- modificar lib/features/room/data/datasources/cloud_relay_datasource.dart — soportar `headers` en `start`, `publishSuccessors` y `authorizeHandover`
- modificar lib/features/room/data/repositories/internet_handover.dart — quitar `secret` de URI y enviarlo en cabecera `Authorization: Bearer`
- modificar lib/features/room/data/datasources/room_succession.dart — secretos individuales por heredero y hashes SHA-256
- modificar lib/features/room/data/datasources/signaling_server_datasource.dart — callbacks `onSuccessorHashesChanged` y `onAuthorizeHandover`
- modificar lib/features/room/data/datasources/signaling_server_routing.dart — emitir `hostSecret` maestro solo al anfitrion y secreto individual a cada heredero no web
- modificar lib/features/room/data/repositories/room_repository_impl.dart — enlazar callbacks al rele y usar `Authorization: Bearer` en `createRoom`
- modificar lib/features/room/data/repositories/room_repository_takeover.dart — conectar loopback antes de `openRelay` y `_yieldUri` IPv6 segura
- modificar test/core/constants/cloud_config_test.dart — verificar `hostSocket` sin `?secret=` y `hostAuthHeaders`
- modificar test/features/room/data/web_participant_test.dart — verificar secreto individual por heredero distinto al maestro
- modificar test/features/room/data/room_succession_test.dart — verificar cabecera `Authorization: Bearer` y secreto individual en invitado
- modificar test/features/room/data/internet_handover_test.dart — actualizar `_FakeCloud` a Bearer + `handover`/`successors` y verificar loopback antes de `openRelay`
- modificar test/features/room/data/internet_outranked_test.dart — actualizar `_FakeCloud` a Bearer + `successors`
- modificar test/features/room/data/internet_successor_refused_test.dart — actualizar `_FakeCloud` a Bearer + `successors`
- modificar test/features/room/data/web_seat_test.dart — actualizar `_FakeCloud` a Bearer + `handover`/`successors`

## Tareas

- [x] T1: Mover secreto de anfitrion a `Authorization: Bearer`, implementar `publishSuccessors`/`authorizeHandover` y secretos individuales por heredero
  - files: lib/core/constants/cloud_config.dart, lib/features/room/data/datasources/cloud_relay_datasource.dart, lib/features/room/data/repositories/internet_handover.dart, lib/features/room/data/datasources/room_succession.dart, lib/features/room/data/datasources/signaling_server_datasource.dart, lib/features/room/data/datasources/signaling_server_routing.dart, test/core/constants/cloud_config_test.dart, test/features/room/data/web_participant_test.dart
  - ac: AC1, AC2, AC3
  - verify: flutter test test/core/constants/cloud_config_test.dart test/features/room/data/web_participant_test.dart
- [x] T2: Enlazar callbacks y Bearer en `RoomRepositoryImpl`, corregir orden loopback en `_takeOver` e IPv6 en `_yieldUri`, actualizar pruebas internet y verificar suite completa
  - files: lib/features/room/data/repositories/room_repository_impl.dart, lib/features/room/data/repositories/room_repository_takeover.dart, test/features/room/data/room_succession_test.dart, test/features/room/data/internet_handover_test.dart, test/features/room/data/internet_outranked_test.dart, test/features/room/data/internet_successor_refused_test.dart, test/features/room/data/web_seat_test.dart
  - ac: AC1, AC2, AC3, AC4
  - verify: flutter analyze && flutter test

## Cierre

### Resumen

- Se movio el secreto de anfitrion fuera de la query string de `/rooms/<id>/host` hacia la cabecera `Authorization: Bearer <secret>`, junto con `X-Frecu-App-Version` (`SEC-010`, `FUNC-003`).
- Se generaron secretos de relevo individuales (128 bits hex) por heredero no web en `SuccessionLedger`, manteniendo el secreto maestro solo para el anfitrion, entregando `null` a invitados web y publicando hashes SHA-256 mediante `{"t":"successors","hashes":[...]}` y `{"t":"handover","nextTerm":...,"nextHash":...}` (`SEC-002`).
- En `_takeOver` se conecta el loopback (`127.0.0.1`) y se ocupa el asiento `isHost` antes de abrir el rele (`openRelay`), anunciando el traspaso solo tras exito y restaurando snapshot local (`_sessionToken`, `_succession`, `_participants`, `_status`, `_probe`) si `openRelay` falla (`SEC-008`).
- En `_yieldUri` se construye la URI local con `Uri(scheme: 'ws', host: rival.address, port: rival.port)` para compatibilidad con IPv6 (`SEC-013`).
- Se resolvieron las pruebas de traspaso por internet con autenticacion Bearer y `successors`/`handover`, verificadas con `flutter analyze && flutter test` en verde. Resuelve `P492`.

### Desviaciones

- En T2 se amplio el alcance con `specty scope add` para reordenar el parametro nombrado requerido `onGuest` antes de `headers` en `CloudRelayDataSource.start` por la regla `always_put_required_named_parameters_first`.
- En `_takeOver` se anadio `_TakeoverSnapshot` para restaurar `_sessionToken`, `_succession`, `_participants`, `_status` y detener `_probe` cuando `openRelay` falla con `409` o por red tras haber completado `_claimHostSeat` en loopback.

### Decisiones

- Se mantuvo `CloudRelayDataSource.isOutranked` acotado a `409` para preservar el contrato de reconexion ante `403`/`404`/`503`.
- No se particionaron los archivos con aviso > 300 lineas porque conservan una responsabilidad cohesiva y estan por debajo del tope de 500 lineas.

### Pendientes

- Ninguno en este corte; la sincronizacion de documentacion de protocolo y `cloud/README.md` sigue en `C5`.
