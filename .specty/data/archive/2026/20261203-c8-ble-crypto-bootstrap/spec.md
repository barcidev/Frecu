---
kind: standard
epic: 20261203-auditoria-v1-correcciones
slice: C8
---

# Cifrado de invitacion BLE GATT, rate limit por central y Crashlytics en release

## Objetivo

Proteger el intercambio de invitaciones por Bluetooth (BLE GATT) para que ni el PIN de acceso ni la clave del punto de acceso Wi-Fi viajen en texto claro por radio y evitar que un atacante bloquee globalmente a los demas invitados (`SEC-011`). Ademas, restringir la activacion de Firebase Crashlytics en `lib/bootstrap.dart` exclusivamente a compilaciones `release` (`kReleaseMode`), evitando telemetria en modo `profile` (`OPS-001`).

## Fuera de alcance

- Emparejamiento obligatorio del sistema operativo por BLE (`readEncrypted`/`writeEncrypted`) que mostraria dialogos de emparejamiento en Android/iOS.
- Configuracion externa de archivos Firebase (`google-services.json` / `GoogleService-Info.plist`).

## Supuestos

- A1: `crypto` ya esta declarado como dependencia directa en `pubspec.yaml` (integrado desde `C2`), lo que permite implementar PBKDF2-HMAC-SHA256, HMAC-SHA256 y cifrado autenticado Encrypt-then-MAC en Dart puro dentro de `domain`.
- A2: Mantener `version = 1` en `_info` agregando el campo opcional `'nonce'` (16 bytes en hexadecimal) mantiene intacto el descubrimiento de salas cercanas (`NearbyRoom`) mientras obliga al flujo GATT `_invite` a operar siempre con prueba HMAC y carga cifrada.

## Criterios de aceptación

- AC1: CUANDO el anfitrion anuncia por BLE y un invitado solicita la invitacion con el PIN correcto ENTONCES `_info` incluye un `nonce` efimero de 16 bytes, el invitado escribe una prueba HMAC-SHA256 derivada de `(PIN, nonce)` sin enviar el PIN en claro, el anfitrion verifica la prueba en tiempo constante y responde con la URI cifrada con IV aleatorio + tag HMAC-SHA256 sin exponer `wk=` ni el PIN en claro, y el invitado descifra y obtiene el `RoomInvite` integro.
- AC2: CUANDO un atacante envia una prueba invalida o altera cualquier byte del texto cifrado o del tag HMAC ENTONCES el anfitrion rechaza la escritura con `insufficientAuthorization` y el invitado rechaza la carga manipulada al fallar la verificacion en tiempo constante del tag.
- AC3: CUANDO una central BLE (`centralA`) acumula 5 intentos fallidos en 30 segundos ENTONCES `BluetoothUnlockGate` bloquea unicamente a `centralA` durante 30 segundos sin bloquear a `centralB`, y acota el registro en memoria a un maximo de 64 centrales desalojando las mas antiguas.
- AC4: CUANDO `bootstrap` inicializa `CrashReporter` ENTONCES solo habilita recoleccion cuando `kReleaseMode` es verdadero (`shouldCollectCrashReports()`), quedando desactivada en `debug` y `profile`.

## Diseño

- `BluetoothInviteProtocol` (`lib/features/bluetooth_invite/domain/entities/bluetooth_invite_protocol.dart`):
  - `generateNonce([Random? random])`: 16 bytes seguros en 32 hex.
  - `encodeInfo(..., {String? nonce})` y `decodeNonce(List<int> bytes)` (valida 32 hex).
  - Derivacion de claves con PBKDF2-HMAC-SHA256 (4096 iteraciones, `salt = utf8("frecu-ble-v1:") || nonceBytes`) produciendo 96 bytes separados en `authKey` (32), `encKey` (32) y `macKey` (32).
  - `unlockProof({required String accessCode, required String nonce})`: 32 bytes `HMAC-SHA256(authKey, "frecu-ble-unlock:" || nonce)`.
  - `encryptInvite({required List<int> plaintext, required String accessCode, required String nonce, Random? random})`: 16 bytes `iv` + keystream CTR con `HMAC-SHA256(encKey, iv || counterBE32)` XOR `plaintext` + 32 bytes `HMAC-SHA256(macKey, "frecu-ble-invite:" || nonce || iv || ciphertext)`.
  - `decryptInvite(List<int> payload, {required String accessCode, required String nonce})`: valida longitud minima (48 bytes) y tag HMAC en tiempo constante (`constantTimeEquals`), luego descifra; devuelve `null` si falla.
  - `BluetoothUnlockGate`: estado por `centralId` (`Map<String, _CentralAttempts>`, `maxTrackedCentrals = 64`), conservando compatibilidad de `check(code, accessCode: ..., centralId: '')` y agregando `checkProof(List<int> proof, {required List<int> expected, String centralId = ''})` con comparacion en tiempo constante.
- `BluetoothInviteRepositoryImpl`:
  - Genera `_nonce` seguro al iniciar o cambiar `roomId`/`accessCode` en `advertise`, calcula `_expectedProof` y cifra la URI con IV fresco por cada central aceptado (`Map<UUID, List<int>> _unlocked`).
  - En `_onWrite`, valida `event.request.value` con `_gate.checkProof(..., centralId: event.central.uuid.toString())`.
  - En `requestInvite`, lee `_info` para obtener `nonce`, escribe `unlockProof(...)` en `_invite`, lee el payload cifrado de `_invite` y lo descifra con `decryptInvite(...)` antes de `ParseInviteFromQr`.
- `lib/bootstrap.dart`:
  - Extrae `bool shouldCollectCrashReports({bool releaseMode = kReleaseMode}) => releaseMode;` y usa `collect: shouldCollectCrashReports()` en lugar de `!kDebugMode`.

## Archivos

- modificar lib/features/bluetooth_invite/domain/entities/bluetooth_invite_protocol.dart — nonce efimero, derivacion PBKDF2, prueba HMAC, Encrypt-then-MAC y BluetoothUnlockGate por centralId acotado
- modificar lib/features/bluetooth_invite/data/repositories/bluetooth_invite_repository_impl.dart — intercambio GATT autenticado/cifrado por central sin PIN ni clave Wi-Fi en claro
- modificar lib/bootstrap.dart — usar kReleaseMode en lugar de !kDebugMode para Crashlytics
- modificar test/features/bluetooth_invite/domain/bluetooth_invite_protocol_test.dart — pruebas de cifrado, manipulacion de tag/ciphertext, comparacion segura y gate por centralId/tope 64
- modificar test/features/bluetooth_invite/data/bluetooth_invite_repository_test.dart — actualizar pruebas GATT al flujo cifrado verificando ausencia de PIN y clave Wi-Fi en claro y aislamiento entre centrales
- modificar test/bootstrap_crash_test.dart — prueba de que la recoleccion de Crashlytics solo se habilita en release (kReleaseMode)

## Tareas

- [x] T1: Implementar cifrado autenticado BLE GATT y BluetoothUnlockGate por centralId con pruebas
  - files: lib/features/bluetooth_invite/domain/entities/bluetooth_invite_protocol.dart, lib/features/bluetooth_invite/data/repositories/bluetooth_invite_repository_impl.dart, test/features/bluetooth_invite/domain/bluetooth_invite_protocol_test.dart, test/features/bluetooth_invite/data/bluetooth_invite_repository_test.dart
  - ac: AC1, AC2, AC3
  - verify: flutter analyze && flutter test test/features/bluetooth_invite/
- [x] T2: Restringir Crashlytics a kReleaseMode en bootstrap.dart y verificar suite completa
  - files: lib/bootstrap.dart, test/bootstrap_crash_test.dart
  - ac: AC4
  - verify: flutter analyze && flutter test

## Riesgos

- R1: 4096 iteraciones de PBKDF2-HMAC-SHA256 en Dart puro podrian sumar algunos milisegundos en tests repetidos - mitigacion: en el anfitrion `_expectedProof` y las claves derivadas se calculan una sola vez por sesion de anuncio (`advertise`), no por cada paquete GATT.

## Cierre

### Resumen

Se sustituyo el intercambio BLE GATT en texto claro por autenticacion con prueba HMAC-SHA256 y cifrado Encrypt-then-MAC (IV aleatorio de 16 bytes + CTR-HMAC-SHA256 + tag HMAC-SHA256) derivado con PBKDF2-HMAC-SHA256 (4096 iteraciones) sobre el PIN y un nonce efimero de 16 bytes anunciado en `_info`, con comparaciones en tiempo constante (`SEC-011`). `BluetoothUnlockGate` ahora aisla los intentos fallidos y el bloqueo de 30 s por `centralId` con un tope LRU de 64 centrales. En `lib/bootstrap.dart`, la recoleccion de Crashlytics paso a depender exclusivamente de `kReleaseMode` mediante `shouldCollectCrashReports()` (`OPS-001`).

### Desviaciones

- Se extrajeron `_prepareSession`, `_checkAdvertisePreconditions`, `_startPeripheral`, `_buildGattService` y `_exchangeEncryptedInvite` en `BluetoothInviteRepositoryImpl` para respetar los limites de longitud y complejidad por funcion.

### Decisiones

- `shouldCollectCrashReports` recibe `bool? releaseMode` opcional para evitar avisos `avoid_redundant_argument_values` en pruebas donde `kReleaseMode` es `const false`.
- En `BluetoothInviteRepositoryImpl`, se cifra la invitacion con un IV nuevo por cada central aceptado y se derivan las claves una sola vez por sesion de anuncio.

### Pendientes

- Ninguno en codigo; la validacion fisica con sniffer BLE queda junto a la matriz de pruebas en dos telefonos reales.
