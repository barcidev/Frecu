---
kind: standard
epic: 20261203-auditoria-v1-correcciones
slice: C10
---

# Token secreto de reconexion (sessionToken) para proteger _heldSeat

## Objetivo

Impedir que un invitado malicioso con el PIN suplante o expulse a otro participante activo o en reconexion (`_heldSeat`) adivinando o copiando su `peerId` y `displayName` publicos (`SEC-008`). El servidor emite un `sessionToken` aleatorio por participante en `welcome` (nunca difundido en `peer_joined` ni `room_state`) y lo exige en tiempo constante para recuperar un asiento guardado o activo.

## Fuera de alcance

- Orden loopback antes de `openRelay` en `_takeOver` (se aborda en `C7`).
- Cambios en `cloud/guest/session.ts` (el invitado web tolera recibir un `peerId` nuevo al reconectar).

## Supuestos

- A1: Agregar `@JsonKey(includeIfNull: false) String? sessionToken` en `SignalingMessage.join` y `SignalingMessage.welcome` es un cambio aditivo que mantiene `signalingProtocolVersion = 1`.
- A2: Al reconectar a un asiento heredado tras traspaso (`_seats`), el nuevo anfitrion aun no conocia el token anterior y emite un `sessionToken` fresco en su `welcome`; la carrera de `isHost` en `_seats` queda cerrada en `C7`.

## Criterios de aceptación

- AC1: CUANDO un participante se une correctamente ENTONCES su `welcome` incluye un `sessionToken` aleatorio de 32 caracteres hexadecimales (128 bits) que no se difunde en `peer_joined` ni `room_state`, y `SignalingMessage` serializa/deserializa `sessionToken` omitiendolo cuando es `null`.
- AC2: CUANDO un segundo cliente envia `join` con el `peerId` y `displayName` de un participante activo o con asiento guardado (`_heldSeat`) sin `sessionToken` o con uno distinto ENTONCES recibe un `peerId` nuevo y el participante original conserva su asiento y su socket abierto.
- AC3: CUANDO el participante legitimo (manualmente o via `RoomRepositoryImpl`) reconecta con su `peerId`, `displayName` y `sessionToken` emitido en `welcome` ENTONCES recupera su mismo `peerId` y puesto en la sucesion (verificado en tiempo constante).

## Diseño

- `SignalingMessage.join` y `SignalingMessage.welcome`: campo opcional `@JsonKey(includeIfNull: false) String? sessionToken`, regenerando `.freezed.dart` y `.g.dart` con `dart run build_runner build -d`.
- `SignalingServerDataSource`: `final Map<String, String> _sessionTokens = {};` (limpiado en `start`, `_handlePeerLeft` y `stop`), helper `_generateSessionToken()` con `Random.secure()` (16 bytes en hex) en `signaling_server_routing.dart`, incluido en `welcome` dentro de `_completeJoin`, y validado en `_heldSeat` con `constantTimeStringEquals`.
- `RoomRepositoryImpl`: almacena `String? _sessionToken`, lo guarda al recibir `welcome` (`room_repository_messages.dart`), lo envia en el `join` de reconexion (`room_repository_reconnection.dart`) y lo limpia al salir o cerrar la sala.

## Archivos

- modificar lib/features/room/data/models/signaling_message.dart — campo opcional `sessionToken` en `join` y `welcome`
- modificar lib/features/room/data/datasources/signaling_server_datasource.dart — mapa `_sessionTokens` y verificacion en tiempo constante en `_heldSeat`
- modificar lib/features/room/data/datasources/signaling_server_routing.dart — generar y enviar `sessionToken` en `welcome`
- modificar lib/features/room/data/repositories/room_repository_impl.dart — campo `_sessionToken`
- modificar lib/features/room/data/repositories/room_repository_messages.dart — guardar `_sessionToken` en `_onWelcomeMessage` y limpiarlo al cerrar/salir
- modificar lib/features/room/data/repositories/room_repository_reconnection.dart — enviar `sessionToken` al reconectar
- modificar test/features/room/data/signaling_message_test.dart — pruebas de `sessionToken` y aridad de `welcome`
- modificar test/features/room/data/signaling_server_test.dart — actualizar aridad de `maybeWhen(welcome: ...)`
- modificar test/features/room/data/seat_hold_test.dart — pruebas de reconexion con `sessionToken` y rechazo de suplantacion sin token o con token invalido

## Tareas

- [x] T1: Anadir `sessionToken` en `SignalingMessage`, proteger `_heldSeat`, propagarlo en `RoomRepositoryImpl` y verificar la suite completa
  - files: lib/features/room/data/models/signaling_message.dart, lib/features/room/data/datasources/signaling_server_datasource.dart, lib/features/room/data/datasources/signaling_server_routing.dart, lib/features/room/data/repositories/room_repository_impl.dart, lib/features/room/data/repositories/room_repository_messages.dart, lib/features/room/data/repositories/room_repository_reconnection.dart, test/features/room/data/signaling_message_test.dart, test/features/room/data/signaling_server_test.dart, test/features/room/data/seat_hold_test.dart
  - ac: AC1, AC2, AC3
  - verify: flutter analyze && flutter test

## Cierre

### Resumen

Se agrego el campo aditivo opcional `sessionToken` en `SignalingMessage.join` y `SignalingMessage.welcome`, emitido por `SignalingServerDataSource` con 128 bits aleatorios seguros (`Random.secure()`, 32 hex) sin difundirse a otros participantes, verificado en tiempo constante (`constantTimeStringEquals`) al reclamar un asiento en `_heldSeat` (`SEC-008`), y guardado/reenviado automaticamente por `RoomRepositoryImpl` al reconectar.

### Desviaciones

- Se extrajo `_matchesSessionToken` para mantener `_heldSeat` dentro del limite de complejidad ciclomatica.

### Decisiones

- Al salir o cerrar la sala se limpia `_sessionToken` en cliente y `_sessionTokens` en servidor.

### Pendientes

Ninguno.
