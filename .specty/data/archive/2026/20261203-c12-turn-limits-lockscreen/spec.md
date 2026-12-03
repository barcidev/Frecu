---
kind: standard
epic: 20261203-auditoria-v1-correcciones
slice: C12
---

# Tope HTTP 64 KB y X-Frecu-App-Version en TURN, renovacion a 50 min y enlace de lockScreenControls

## Objetivo

Acotar a 64 KB la lectura HTTP y enviar la cabecera `X-Frecu-App-Version` en `TurnCredentialsDataSource` (`PERF-002`, `FUNC-003`), reducir el intervalo de renovacion de credenciales TURN a 50 minutos para alinearlo con el TTL de 1 hora de `frecu-cloud` (`SEC-001`), y conectar `Preferences.lockScreenControls` al canal nativo `frecu/room_service` (`SEC-017`, resuelve `P489`).

## Fuera de alcance

- Cambios nativos en `FrecuRoomService.kt` (ya cerrados en `C3`).
- Preferencia e interruptor de UI en `SettingsPage` (ya cerrados en `C2`).
- Cambios en `CloudRelayDataSource` y traspaso (corresponden a `C7`).

## Supuestos

- A1: `TurnCredentialsDataSource.fetch` replica exactamente el patron de `InviteAliasDataSource` (`maxResponseBytes = 65536`, `X-Frecu-App-Version` cacheada desde `PackageInfo.fromPlatform()` con respaldo `'1.0.0'`), devolviendo `[IceServer.cloudflareStun]` cuando el cuerpo supera 64 KB o el estado HTTP no es `200`.

## Criterios de aceptación

- AC1: CUANDO `TurnCredentialsDataSource.fetch` recibe `Content-Length > 65536` o un flujo chunked mayor a `65536` bytes ENTONCES aborta la lectura y devuelve `[IceServer.cloudflareStun]` sin lanzar excepcion; las respuestas JSON validas `<= 65536` bytes se parsean normalmente.
- AC2: CUANDO `TurnCredentialsDataSource.fetch` ejecuta `POST /rooms/<id>/turn` ENTONCES envia la cabecera `X-Frecu-App-Version` (inyectada o cacheada desde `PackageInfo.fromPlatform()`, con respaldo `'1.0.0'`) y devuelve `[IceServer.cloudflareStun]` ante `426` sin leer el cuerpo.
- AC3: CUANDO una frecu por internet permanece activa ENTONCES `turnRenewalInterval` es `Duration(minutes: 50)` y solicita credenciales TURN nuevas a los 50 minutos (y no a los 49 min).
- AC4: CUANDO se inicia o actualiza `ForegroundServiceDataSource` o cambia `Preferences.lockScreenControls` ENTONCES envia `"lockScreenControls"` (booleano, `true` por defecto) en `start` y `update` del canal `frecu/room_service`.

## Diseño

- `TurnCredentialsDataSource`: añade `maxResponseBytes = 64 * 1024`, `appVersionHeader = 'X-Frecu-App-Version'`, `fallbackAppVersion = '1.0.0'`, parametros opcionales `appVersion` y `appVersionLoader`, comprueba `statusCode == 200` antes de leer el cuerpo y usa `_readBody(response)` con `BytesBuilder` cancelando al superar `65536` bytes.
- `room_provider.dart`: actualiza `turnRenewalInterval` a `Duration(minutes: 50)` y en `foregroundServiceDataSource(Ref ref)` sincroniza `preferencesProvider`'s `lockScreenControls` inicial y por `ref.listen` hacia `dataSource.setLockScreenControls(enabled: ...)`.
- `ForegroundServiceDataSource`: añade `_lockScreenControls = true`, metodo `setLockScreenControls({required bool enabled})`, incluye `'lockScreenControls': _lockScreenControls` en `start` y en el mapa de `update` (`_withVisibility(...)`).

## Archivos

- modificar lib/features/room/data/datasources/turn_credentials_datasource.dart — tope de 64 KB y cabecera `X-Frecu-App-Version`
- modificar lib/features/room/data/datasources/foreground_service_datasource.dart — `setLockScreenControls` y envio de `"lockScreenControls"` en `start` y `update`
- modificar lib/features/room/presentation/providers/room_provider.dart — `turnRenewalInterval = Duration(minutes: 50)` y sincronizacion de `lockScreenControls`
- crear test/features/room/data/turn_credentials_datasource_test.dart — pruebas de tope 64 KB (`Content-Length` y chunked), cabecera `X-Frecu-App-Version` y estado `426`
- modificar test/features/room/presentation/turn_renewal_test.dart — actualizar expectativa de 3 h 30 m a 50 min (`AC3`)
- modificar test/features/room/data/foreground_service_datasource_test.dart — pruebas de envio de `"lockScreenControls"` en `start`, `update` y `setLockScreenControls` (`AC4`)

## Tareas

- [x] T1: Endurecer `TurnCredentialsDataSource`, actualizar `turnRenewalInterval` a 50 min, enlazar `lockScreenControls` y verificar la suite completa
  - files: lib/features/room/data/datasources/turn_credentials_datasource.dart, lib/features/room/data/datasources/foreground_service_datasource.dart, lib/features/room/presentation/providers/room_provider.dart, test/features/room/data/turn_credentials_datasource_test.dart, test/features/room/presentation/turn_renewal_test.dart, test/features/room/data/foreground_service_datasource_test.dart
  - ac: AC1, AC2, AC3, AC4
  - verify: flutter analyze && flutter test

## Cierre

### Resumen

Se implemento el tope de lectura HTTP de 64 KB (`Content-Length` y flujo chunked), la cabecera `X-Frecu-App-Version` cacheada con respaldo `'1.0.0'` y el manejo de respuestas no `200` (incluido `426`) en `TurnCredentialsDataSource` (`PERF-002`, `FUNC-003`). Se redujo `turnRenewalInterval` a `Duration(minutes: 50)` para alinearlo con el TTL de 1 hora de `frecu-cloud` (`SEC-001`). Se enlazo `Preferences.lockScreenControls` en `foregroundServiceDataSource` enviando `"lockScreenControls"` en `start` y `update` del canal `frecu/room_service` (`SEC-017`, resuelve `P489`).

### Desviaciones

Ninguna.

### Decisiones

- `room_provider.dart` lee `next.asData?.value.lockScreenControls` en `ref.listen(..., fireImmediately: true)` para evitar propagar excepciones en pruebas donde `preferencesProvider` no tiene datos disponibles.

### Pendientes

Ninguno.
