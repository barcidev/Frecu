---
kind: standard
epic: 20261203-auditoria-v1-correcciones
slice: C4
---

# Endurecimiento del servidor local de senalizacion

## Objetivo

Endurecer el servidor WebSocket embebido (`SignalingServerDataSource`), el contrato de `SignalingConnection` y la validacion de `host_probe` frente a falsificacion de cliente web, emision anticipada de TURN, fuerza bruta de PIN, DoS local, coordenadas GPS invalidas, secuestro local por `host_probe`, spam de alertas SOS y logica exclusiva de pruebas (`SEC-001` `admit()`, `SEC-002` `open.w`, `SEC-003` PIN en tiempo constante, `SEC-006`, `SEC-007` servidor, `SEC-013`, `FUNC-002` cooldown SOS y `FUNC-003` eliminar `'Bob'`).

## Fuera de alcance

- `sessionToken` en `SignalingMessage.welcome`/`join` para `_heldSeat` (`SEC-008`), tope de 128 en `PeerConnectionDataSource` (`SEC-017`) y validacion GPS cliente en `LocationRepositoryImpl`/`GeoPoint` (`SEC-007` cliente) — se mueven al corte `C10` de la epica.
- Secretos individuales por heredero, cabecera `Authorization: Bearer`, orden loopback en `_takeOver`, renovacion TURN a 50 min, tope HTTP en `TurnCredentialsDataSource` y enlace de `lockScreenControls` — corresponden a `C7`.

## Supuestos

- A1: `SignalingConnection` incorpora `bool get web` (alimentado por `open.w == true` del Worker en `_RelayConnection`) y `void admit()` (envia `{"t":"admit","c":id}` al Worker tras enviar `welcome`).
- A2: `SuccessionLedger` conserva todas las IPs historicas vistas en la sesion (`_knownAddresses`, limpiadas solo en `clear()`) para validar `host_probe` sin romper pruebas ni reconexiones locales legitimas.

## Criterios de aceptación

- AC1: CUANDO un invitado remoto conecta con `open.w == true` aunque omita `"client":"web"` en `join` ENTONCES el servidor lo marca `web: true` (fuera de sucesion y sin `hostSecret`), y tras enviar `welcome` a cualquier invitado admitido invoca `channel.admit()` enviando `{"t":"admit","c":id}` al rele.
- AC2: CUANDO `CodeGuard.admits` valida el PIN de acceso ENTONCES compara el codigo en tiempo constante (`constantTimeStringEquals`).
- AC3: CUANDO llegan mas de 16 conexiones simultaneas sin `join`, un mensaje mayor a 64 KB (`65536` caracteres), un `displayName` vacio o mayor a 20 caracteres, o mas de 60 mensajes/s por socket ENTONCES `SignalingServerDataSource` cierra la conexion excedente o sobredimensionada, recorta `displayName` a 20 caracteres (rechazando vacios) y descarta el exceso de tasa.
- AC4: CUANDO llega un mensaje `position` con `lat`/`lon` no finitas (`1e309` / `double.infinity` / `double.nan`) o fuera de `[-90, 90]` / `[-180, 180]` ENTONCES `SignalingServerDataSource` lo descarta sin reenviarlo.
- AC5: CUANDO llega un `host_probe` desde una IP ausente en `_knownAddresses`, con `port` fuera de `1..65535`, o con `probe.term > succession.term + 1` ENTONCES se rechaza sin disparar `onRival`; `HostProbe.ask` construye la URI con `Uri(scheme: 'ws', host: address, port: port)`.
- AC6: CUANDO un participante envia multiples `quick_message` o alertas `sos` seguidas ENTONCES el servidor aplica cooldown por `peerId` (1 `quick_message` cada 2 s y 1 `sos` cada 10 s), y `_checkPeerTimeouts` no contiene logica especial para `displayName == 'Bob'`.

## Diseño

- `SignalingConnection`: `bool get web`, `void admit()`, y funcion `constantTimeStringEquals(String a, String b)` usada por `CodeGuard.admits`.
- `_RelayConnection` (`cloud_relay_datasource.dart`): pasa `web: envelope['w'] == true` y envia `{'t': 'admit', 'c': _id}` en `admit()`.
- `SuccessionLedger`: `final Set<String> _knownAddresses = {};` alimentado en `add` y `seed`, consultado con `knowsAddress(String address)`.
- `HostRival.challenging` / `HostProbe.ask`: valida `probe.port >= 1 && probe.port <= 65535`, `probe.term <= term + 1` y usa `Uri(scheme: 'ws', host: address, port: port)`.
- `SignalingServerDataSource` y `signaling_server_routing.dart`:
  - `maxUnjoinedConnections = 16`, `maxMessageChars = 64 * 1024`, `maxDisplayNameLength = 20`, `maxMessagesPerSecond = 60`, `quickMessageCooldown = Duration(seconds: 2)`, `sosCooldown = Duration(seconds: 10)`, `DateTime Function()? clock`.
  - `_normalizeDisplayName(String raw)`: recorta espacios, rechaza si queda vacio, trunca a 20 runas.
  - `_isValidPosition(double? lat, double? lon)`: permite ambos `null` (dejar de compartir) o ambos finitos dentro de `[-90, 90]` y `[-180, 180]`.
  - `_allowQuickMessage(String from, String kind)`: controla cooldown por `peerId` (independiente para `sos` de 10 s y otros `quick_message` de 2 s).
  - Elimina `(_isTest && participant.displayName == 'Bob')` en `_checkPeerTimeouts`.

## Archivos

- modificar lib/features/room/data/datasources/signaling_connection.dart — `web`, `admit()` y comparacion en tiempo constante en `CodeGuard`
- modificar lib/features/room/data/datasources/cloud_relay_datasource.dart — leer `open.w` y enviar `{"t":"admit","c":id}` en `_RelayConnection`
- modificar lib/features/room/data/datasources/room_succession.dart — registrar `_knownAddresses` historicas en `SuccessionLedger`
- modificar lib/features/room/data/datasources/host_probe.dart — validar `port` `1..65535`, `term <= term + 1` y URI IPv6 segura
- modificar lib/features/room/data/datasources/signaling_server_datasource.dart — limites WS (`16`, `64 KB`, tasa), `displayName` <= 20, `channel.web`/`channel.admit()`, `host_probe` endurecido y quitar `'Bob'`
- modificar lib/features/room/data/datasources/signaling_server_routing.dart — validar `position` y cooldown en `quick_message`/`sos`
- modificar test/features/room/data/code_guard_test.dart — prueba de comparacion en tiempo constante
- modificar test/features/room/data/web_participant_test.dart — pruebas de `channel.web` (`open.w`) y `channel.admit()`
- modificar test/features/room/data/host_probe_test.dart — pruebas de IP desconocida, puerto invalido y salto de turno
- modificar test/features/room/data/signaling_server_test.dart — pruebas de limites WS, `displayName`, `position`, cooldown SOS y timeout sin `'Bob'`

## Tareas

- [x] T1: Endurecer `SignalingConnection`, `CloudRelayDataSource`, `SuccessionLedger` y `HostProbe` con pruebas
  - files: lib/features/room/data/datasources/signaling_connection.dart, lib/features/room/data/datasources/cloud_relay_datasource.dart, lib/features/room/data/datasources/room_succession.dart, lib/features/room/data/datasources/host_probe.dart, test/features/room/data/code_guard_test.dart, test/features/room/data/web_participant_test.dart, test/features/room/data/host_probe_test.dart
  - ac: AC1, AC2, AC5
  - verify: flutter analyze && flutter test test/features/room/data/code_guard_test.dart test/features/room/data/host_probe_test.dart
- [x] T2: Endurecer `SignalingServerDataSource` y `signaling_server_routing.dart`, eliminar `'Bob'` y verificar suite completa
  - files: lib/features/room/data/datasources/signaling_server_datasource.dart, lib/features/room/data/datasources/signaling_server_routing.dart, test/features/room/data/web_participant_test.dart, test/features/room/data/host_probe_test.dart, test/features/room/data/signaling_server_test.dart
  - ac: AC1, AC3, AC4, AC5, AC6
  - verify: flutter analyze && flutter test

## Riesgos

- R1: El limite de 60 mensajes/s por socket no debe afectar rafagas normales de candidatos ICE en tests - mitigacion: 60 mensajes/s con ventana de 1 s supera ampliamente la senalizacion WebRTC normal (<= 6 pares).

## Cierre

### Resumen

Se endurecio el servidor de senalizacion embebido (`SignalingServerDataSource` y `signaling_server_routing.dart`), `SignalingConnection`, `CloudRelayDataSource`, `SuccessionLedger` y `HostProbe`: bandera `web` confiable desde `open.w` del Worker (`SEC-002`), confirmacion explicita `admit()` tras `welcome` (`SEC-001`), comparacion de PIN en tiempo constante con `constantTimeStringEquals` (`SEC-003`), limites de 16 sockets sin `join`, 64 KB por mensaje, 60 mensajes/s por socket y `displayName` <= 20 runas (`SEC-006`), validacion de coordenadas `position` finitas y en rango en servidor (`SEC-007`), `host_probe` restringido a `_knownAddresses`, puerto `1..65535`, `term <= current + 1` y URI IPv6 segura (`SEC-013`), cooldown por `peerId` para `quick_message` (2 s) y `sos` (10 s) (`FUNC-002`), y eliminacion de la logica especial `'Bob'` (`FUNC-003`).

### Desviaciones

- `C4` se estrecho para respetar el limite de tamano de Specty; `sessionToken` en `_heldSeat` (`SEC-008`), tope de 128 en `PeerConnectionDataSource` (`SEC-017`) y validacion GPS cliente (`SEC-007`) pasan al corte nuevo `C10` de la epica.
- Para mantener la compatibilidad de `createRoom()` sin `displayName` en `internet_room_test.dart`, se permite `displayName` vacio unicamente para el primer participante local (`!channel.remote && _participants.isEmpty`), rechazando nombres vacios o solo espacios para cualquier invitado.
- Se ubicaron helpers de entrada/join (`_onIncoming`, `_prepareJoin`, `_buildParticipant`, `_completeJoin`) en `signaling_server_routing.dart` para mantener `signaling_server_datasource.dart` bajo el limite de 500 lineas y complejidad <= 10.

### Decisiones

- `SuccessionLedger._knownAddresses` conserva las IPs historicas de toda la sesion (limpiadas solo en `clear()`) para validar `host_probe` incluso tras la salida temporal de un miembro.

### Pendientes

- Ajustar la epica para anadir `C10` (`sessionToken` en `_heldSeat`, `pendingIce` 128 y validacion GPS cliente) antes de `C7`.
