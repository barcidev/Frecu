---
kind: standard
epic: 20261203-auditoria-v1-correcciones
slice: C9
---

# Lectura HTTP acotada a 64 KB y cabecera X-Frecu-App-Version en InviteAliasDataSource

## Objetivo

Corregir los hallazgos PERF-002 (tope de 64 KB al leer el cuerpo HTTP) y FUNC-003 (envío de `X-Frecu-App-Version` y manejo de `426 Upgrade Required`) en `InviteAliasDataSource` y reflejar el aviso de versión incompatible al abrir enlaces cortos en el lobby, evitando consumo no acotado de memoria y fallos no controlados ante clientes obsoletos.

## Fuera de alcance

- Cambios en `TurnCredentialsDataSource` u otros archivos de `lib/features/room/**`, `lib/features/settings/**`, `lib/core/**`, `lib/i18n/**`, `cloud/`, `web/`, `docs/` o `pubspec.yaml`.
- Cambios en las traducciones existentes (se reutiliza `t.lobby.join.versionMismatch` ya disponible en español e inglés).
- Nuevas dependencias en `pubspec.yaml` (`package_info_plus` ya forma parte del proyecto).

## Supuestos

- A1: El Worker `frecu-cloud` valida `X-Frecu-App-Version` como semver (`major.minor.patch` con sufijo opcional) en `cloud/src/index.ts` y responde `426` cuando la versión es menor a `MIN_APP_VERSION`.
- A2: Un cuerpo de respuesta HTTP que excede 64 KB (`65536` bytes) se trata como fallo de red (`Failure.network()`), consistente con el resto de errores de transporte y decodificación de `InviteAliasDataSource`.
- A3: En entornos de prueba sin canal de plataforma para `package_info_plus`, el respaldo `'1.0.0'` mantiene intacta la compatibilidad con los constructores y pruebas existentes.

## Criterios de aceptación

- AC1: CUANDO `InviteAliasDataSource.resolve` recibe una respuesta HTTP `200` con `Content-Length > 65536` (64 KB) ENTONCES devuelve `Failure.network()` sin suscribirse al cuerpo ni esperar a que termine la transferencia.
- AC2: CUANDO `InviteAliasDataSource.resolve` recibe una respuesta HTTP `200` chunked (sin `Content-Length`) cuyo flujo supera `65536` bytes ENTONCES cancela la suscripción al superar el límite y devuelve `Failure.network()` sin leer el resto del cuerpo; si el cuerpo JSON válido tiene `<= 65536` bytes ENTONCES devuelve la invitación normalmente.
- AC3: CUANDO `InviteAliasDataSource.resolve` envía `GET /a/<alias>` ENTONCES incluye la cabecera `X-Frecu-App-Version` con `appVersion` si se inyectó o con el valor cacheado de `PackageInfo.fromPlatform()`, usando `'1.0.0'` como respaldo si la lectura de plataforma falla o llega vacía.
- AC4: CUANDO el punto de encuentro responde `426 Upgrade Required` ENTONCES `InviteAliasDataSource.resolve` devuelve `Failure.versionMismatch()` sin lanzar excepción ni leer el cuerpo, y `LobbyPage` muestra el toast `t.lobby.join.versionMismatch` sin abrir la tarjeta de invitación.

## Diseño

- En `InviteAliasDataSource`:
  - Constantes públicas `maxResponseBytes = 64 * 1024`, `appVersionHeader = 'X-Frecu-App-Version'` y `fallbackAppVersion = '1.0.0'`.
  - Parámetros opcionales `appVersion` y `appVersionLoader` en el constructor para mantener compatibilidad total con los invocadores existentes y facilitar pruebas deterministas del cacheo y respaldo.
  - `_resolveAppVersion()` memoriza un `Future<String>` por instancia para evitar llamadas repetidas a `PackageInfo.fromPlatform()` incluso bajo invocaciones concurrentes.
  - `_failureForStatus(statusCode, version)` evalúa el código de estado antes de leer el cuerpo (`404` -> `Failure.hostUnreachable()`, `426` -> `Failure.versionMismatch()`, cualquier otro `!= 200` -> `Failure.network()`).
  - `_readBody(response)` valida primero `response.contentLength > maxResponseBytes` y luego acumula chunks en `BytesBuilder`, abortando con `return null` (cancelando la suscripción `await for`) en cuanto el acumulado supera `maxResponseBytes`; `finally` ejecuta `client.close(force: true)`.
- En `LobbyPage._linkFailure(Failure)`:
  - Añadir el caso `versionMismatch: () => t.lobby.join.versionMismatch` antes de `orElse`.

## Archivos

- modificar lib/features/lobby/domain/repositories/invite_alias_lookup.dart — documentar `Failure.versionMismatch()` ante `426` y rechazo de respuestas > 64 KB
- modificar lib/features/lobby/data/datasources/invite_alias_datasource.dart — tope de 64 KB en lectura HTTP, cabecera `X-Frecu-App-Version` cacheada y manejo de `426`
- modificar lib/features/lobby/presentation/pages/lobby_page.dart — mapear `Failure.versionMismatch()` al aviso de versión incompatible en `_linkFailure`
- modificar test/features/lobby/data/invite_alias_datasource_test.dart — pruebas unitarias de tope 64 KB (`Content-Length` y chunked), cabecera `X-Frecu-App-Version` y respuesta `426`
- modificar test/features/lobby/presentation/invite_https_link_test.dart — prueba de widget para toast de `Failure.versionMismatch()` al abrir enlace corto

## Tareas

- [x] T1: Implementar tope de 64 KB, cabecera `X-Frecu-App-Version` y manejo de `426` en `InviteAliasDataSource` con pruebas unitarias
  - files: lib/features/lobby/domain/repositories/invite_alias_lookup.dart, lib/features/lobby/data/datasources/invite_alias_datasource.dart, test/features/lobby/data/invite_alias_datasource_test.dart
  - ac: AC1, AC2, AC3, AC4
  - verify: flutter analyze && flutter test test/features/lobby/data/invite_alias_datasource_test.dart
- [x] T2: Mapear `Failure.versionMismatch()` en `LobbyPage` y verificar la suite completa
  - files: lib/features/lobby/presentation/pages/lobby_page.dart, test/features/lobby/presentation/invite_https_link_test.dart
  - ac: AC4
  - verify: flutter analyze && flutter test

## Riesgos

- R1: En pruebas sin inicialización del binding de Flutter, `PackageInfo.fromPlatform()` lanza `FlutterError` o `MissingPluginException` — mitigado capturando `on Object` en el cargador de versión y retornando el respaldo `'1.0.0'`.
- R2: Al abortar una respuesta HTTP > 64 KB con `Content-Length` o flujo chunked abierto, una lectura pendiente podría colgar la conexión — mitigado retornando antes de suscribirse o saliendo del `await for` (que cancela la suscripción) y cerrando el cliente en `finally` con `client.close(force: true)`.

## Cierre

### Resumen

Se implemento el tope de 64 KB (`maxResponseBytes = 65536`) en `InviteAliasDataSource` (validando `Content-Length` y flujo chunked), la cabecera `X-Frecu-App-Version` cacheada desde `PackageInfo.fromPlatform()` con respaldo `'1.0.0'`, el manejo de `426 Upgrade Required` devolviendo `Failure.versionMismatch()` y su aviso correspondiente en `LobbyPage`, cubiertos con pruebas unitarias y de widget.

### Desviaciones

Ninguna.

### Decisiones

- Se mantuvo la compatibilidad de constructores en `InviteAliasDataSource` con parametros opcionales `appVersion` y `appVersionLoader`.

### Pendientes

Ninguno.
