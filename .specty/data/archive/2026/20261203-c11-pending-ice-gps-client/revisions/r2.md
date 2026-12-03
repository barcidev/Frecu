---
kind: standard
epic: 20261203-auditoria-v1-correcciones
slice: C11
---

# Tope de 128 candidatos ICE pendientes y validacion de coordenadas GPS en cliente

## Objetivo

Acotar en memoria la cola `_pendingIceCandidates` a 128 entradas por par en `PeerConnectionDataSource` (`SEC-017`) y proteger al cliente Flutter (`LocationRepositoryImpl` y `CompassPoint.of`) frente a coordenadas `position` no finitas (`Infinity`/`NaN`) o fuera de rango (`SEC-007`).

## Fuera de alcance

- Validacion de `position` en servidor (ya cerrada en `C4`).
- Tope de `pendingIce`/`early` en invitado web (ya cerrado en `C6`).

## Supuestos

- A1: Descartar candidatos ICE mas alla de 128 por par antes de recibir la descripcion remota no afecta sesiones WebRTC normales (tipicamente <= 20 candidatos por par).

## Criterios de aceptación

- AC1: CUANDO `PeerConnectionDataSource` recibe mas de 128 mensajes `ice` de un par antes de fijar la descripcion remota ENTONCES conserva como maximo 128 candidatos pendientes en cola para ese par y descarta el exceso sin lanzar excepcion.
- AC2: CUANDO `LocationRepositoryImpl` recibe un mensaje `position` con `lat`/`lon` no finitas (`double.infinity`, `double.nan`) o fuera de `[-90, 90]` / `[-180, 180]` ENTONCES lo ignora sin alterar el mapa de pares ni lanzar excepcion.
- AC3: CUANDO se invoca `CompassPoint.of(double.nan)` o `CompassPoint.of(double.infinity)` o `CompassPoint.of(double.negativeInfinity)` ENTONCES devuelve `CompassPoint.n` sin lanzar `UnsupportedError`.

## Diseño

- `PeerConnectionDataSource`: constante publica `maxPendingIceCandidates = 128`; en `_handleIce`, si `queue.length < maxPendingIceCandidates` agrega el candidato.
- `LocationRepositoryImpl._onMessage`: si `lat == null || lon == null` elimina el par; si `!lat.isFinite || !lon.isFinite || lat < -90 || lat > 90 || lon < -180 || lon > 180` retorna sin emitir cambios.
- `CompassPoint.of(double degrees)`: `if (!degrees.isFinite) return CompassPoint.n;`.

## Archivos

- modificar lib/features/room/data/datasources/peer_connection_datasource.dart — limitar `_pendingIceCandidates` a 128 entradas por par
- modificar lib/features/location/data/repositories/location_repository_impl.dart — descartar `lat`/`lon` no finitas o fuera de rango
- modificar lib/features/location/domain/entities/geo_point.dart — devolver `CompassPoint.n` si `!degrees.isFinite`
- modificar test/features/room/data/peer_connection_datasource_test.dart — prueba de tope de 128 candidatos ICE pendientes
- modificar test/features/location/data/location_repository_test.dart — prueba de rechazo de `lat`/`lon` invalidas
- modificar test/features/location/domain/geo_test.dart — prueba de `CompassPoint.of` con `NaN` e `Infinity`

## Tareas

- [x] T1: Acotar `_pendingIceCandidates` a 128, validar GPS en `LocationRepositoryImpl` y proteger `CompassPoint.of` con pruebas y verificacion completa
  - files: lib/features/room/data/datasources/peer_connection_datasource.dart, lib/features/location/data/repositories/location_repository_impl.dart, lib/features/location/domain/entities/geo_point.dart, test/features/room/data/peer_connection_datasource_test.dart, test/features/location/data/location_repository_test.dart, test/features/location/domain/geo_test.dart
  - ac: AC1, AC2, AC3
  - verify: flutter analyze && flutter test

## Cierre

### Resumen

Se limito la cola `_pendingIceCandidates` a 128 entradas por par en `PeerConnectionDataSource` (`SEC-017`), se validaron `lat`/`lon` finitas y en rango `[-90, 90]` / `[-180, 180]` en `LocationRepositoryImpl` (`_isValidCoords`) y se protegio `CompassPoint.of` devolviendo `CompassPoint.n` ante `NaN`/`Infinity` (`SEC-007`), con pruebas unitarias en las tres capas.

### Desviaciones

- Se extrajo el helper estatico `_isValidCoords` en `LocationRepositoryImpl` para mantener `_onMessage` dentro del limite de complejidad ciclomatica.

### Decisiones

- Ninguna adicional a la spec.

### Pendientes

Ninguno.
