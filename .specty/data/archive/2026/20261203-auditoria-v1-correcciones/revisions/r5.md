---
kind: epic
---

# Correccion de hallazgos de auditoria v1.0

## Objetivo

Corregir de punta a punta todos los hallazgos tecnicos, de seguridad, rendimiento, configuracion, cumplimiento y documentacion confirmados en `AUDIT_REPORT.md` (SEC-001 a SEC-017, PERF-001 a PERF-002, FUNC-001 a FUNC-003, OPS-001 a OPS-002 y STORE-001) antes del lanzamiento v1.0 de Frecu. El usuario y sus salas quedan protegidos contra abuso de TURN/DO, secuestro de anfitrion, fuerza bruta del PIN, exposicion de claves Wi-Fi y fallos de red/plataforma.

## Fuera de alcance

- Operaciones externas en Cloudflare Dashboard (upgrade a Workers Paid, alertas/Notifications, reglas WAF/Bot Fight Mode, rotacion de `TURN_KEY_ID`/`TURN_KEY` y despliegue real).
- Creacion de proyecto Firebase ni agregado de `google-services.json` o `GoogleService-Info.plist`.
- Huella SHA-256 real de Google Play App Signing (queda parametrizada por variable de entorno `ANDROID_CERT_SHA256`, vacia en produccion hasta configurarla).
- Pruebas manuales en 2 telefonos fisicos, grabacion de videos de Foreground Service / ubicacion para tiendas y formularios web de Google Play Console / App Store Connect.
- Consolidacion de las 2 worktrees previas de Specty (`20261117-fiabilidad-de-la-voz-cierre-enlaces-caidos-ptt` y `20261117-probar-en-telefonos-reales`) y `git push` a `origin/develop`.

## Supuestos

- A1: El contrato acordado entre `frecu-cloud` y la app Flutter usa cabecera `Authorization: Bearer <secret>` en `/rooms/<id>/host`, sobres `{"t":"admit","c":...}`, `{"t":"successors","hashes":[...]}`, `{"t":"handover","nextTerm":...,"nextHash":...}`, campo `w: true` en `open` para invitados web, y cabecera opcional `X-Frecu-App-Version`.
  - impacto: alto
- A2: `flutter_secure_storage` y `crypto` (ya presente en `pubspec.lock`) se anaden a `pubspec.yaml` para cifrado de invitacion BLE y resguardo seguro de credenciales de hotspot en Android Keystore / iOS Keychain.
- A3: El TTL de credenciales TURN pasa a `3600` segundos (1 hora) con renovacion automatica cada 50 minutos tanto en Flutter como en el invitado web.
- A4: Los controles de microfono en pantalla bloqueada Android permanecen visibles por defecto (`VISIBILITY_PUBLIC`) con un ajuste en Configuracion para cambiarlos a `VISIBILITY_PRIVATE`.

## Criterios de aceptación

- AC1: CUANDO un cliente excede la tasa en `/rooms/<id>/host`, `/rooms/<id>/guest`, `/a/<alias>` o `/<alias>`, o solicita `POST /rooms/<id>/turn` como invitado antes de que el anfitrion envie `{"t":"admit","c":...}` ENTONCES `frecu-cloud` responde `429` o `403` respectivamente y emite credenciales TURN con TTL de 3600 s.
- AC2: CUANDO un invitado conecta sin `"client":"web"` desde navegador o intenta reemplazar al anfitrion vivo o saltar a `term > current + 1` ENTONCES `Room` DO marca `open.w = true` por `Origin`, rechaza `term > current + 1` y rechaza relevos mientras el anfitrion este conectado sin `handover` autorizado; la app nunca difunde el `hostSecret` maestro en `room_state` y solo comparte secretos de relevo individuales con herederos no web registrados por hash en el DO.
- AC3: CUANDO un atacante intenta adivinar el PIN de 4 digitos rotando direcciones dentro de un prefijo IPv6 `/64` o disparando rechazos repetidos ENTONCES `Room` DO envia el hash de red `n` en `open.k`, aplica pausa temporal tras rechazos excesivos en la sala y el anfitrion compara el PIN en tiempo constante.
- AC4: CUANDO el usuario guarda credenciales de hotspot personal en la app ENTONCES se almacenan cifradas en `flutter_secure_storage` (migrando y borrando cualquier clave previa en `SharedPreferences`) y `AndroidManifest.xml` declara `android:allowBackup="false"`.
- AC5: CUANDO se consulta `/.well-known/assetlinks.json` en produccion sin `ANDROID_CERT_SHA256` configurado ENTONCES no incluye la huella SHA-256 de depuracion (que queda restringida a `[env.staging]`), `workers_dev` y `preview_urls` estan desactivados en produccion para `frecu-cloud` y `frecu-web`, y ambos definen entorno `staging`.
- AC6: CUANDO un cliente en red local envia mas de 16 sockets sin `join`, tramas mayores a 64 KB, `displayName` > 20 caracteres, coordenadas `position` no finitas o fuera de rango (`lat: 1e309`), exceso de `quick_message`/`sos`, o `host_probe` desde IP desconocida/puerto invalido ENTONCES `SignalingServerDataSource` y `LocationRepositoryImpl` lo bloquean/normalizan sin lanzar excepciones (`CompassPoint.of(double.nan)` es seguro).
- AC7: CUANDO un participante intenta reclamar un `peerId` activo sin su `sessionToken` o un invitado reconecta durante `_takeOver` ENTONCES el servidor rechaza la suplantacion y el nuevo anfitrion ocupa su asiento local por loopback antes de abrir el rele remoto.
- AC8: CUANDO el anfitrion conecta a `/rooms/<id>/host` ENTONCES envia el secreto en cabecera `Authorization: Bearer <secret>` (nunca en query string) y `Room` DO lo verifica con `crypto.subtle.timingSafeEqual`.
- AC9: CUANDO dos telefonos intercambian una invitacion por BLE GATT ENTONCES ni el PIN ni la clave Wi-Fi viajan en texto claro (prueba HMAC y carga cifrada derivada de PIN + nonce efimero) y `BluetoothUnlockGate` bloquea intentos fallidos por `central.uuid`.
- AC10: CUANDO el telefono Android esta bloqueado o se destruye el motor Flutter ENTONCES NFC HCE exige desbloqueo (`requireDeviceUnlock="true"`) y limpia `FrecuNfcHostService.ndefFile`; en iOS `ShareAudioReceiver.swift` siempre completa `FlutterResult` al cancelarse un enlace y `Info.plist` declara `ITSAppUsesNonExemptEncryption=false`; en Android `bundleRelease`/`assembleRelease` falla si falta `key.properties`.
- AC11: CUANDO se compila y sirve `frecu-cloud` y `frecu-web` ENTONCES `invitado.js.map` no se publica en `build/public`, `relay=1` y `?diag=1` persistente estan desactivados en produccion, todas las respuestas incluyen HSTS y `nosniff`, los WebSockets validan `Origin`, `/invitado.html` devuelve `404`, `/unirse.html` permite `camera=(self)`, `GET /healthz` responde `200`, alias inexistentes devuelven `404` cacheable, `turn.ts` usa timeout de 4 s y `Room` evita escrituras SQLite redundantes.
- AC12: CUANDO una sesion dura mas de 1 hora o se reconecta ENTONCES tanto el invitado web como la app Flutter renuevan credenciales TURN cada 50 min y tras `rejoined`, las colas `pendingIce`/`early` estan acotadas a 128 entradas, `STATES` se limpia al destruir `RoomScreen`, las lecturas HTTP en Dart tienen tope de 64 KB y el usuario puede ocultar controles en pantalla bloqueada desde Configuracion (`VISIBILITY_PRIVATE`).
- AC13: CUANDO se ejecutan auditorias de dependencias, tests y revision documental ENTONCES `npm audit` y `osv-scanner` reportan 0 vulnerabilidades en `cloud/`, `bootstrap.dart` usa `kReleaseMode`, se elimina el desvio `'Bob'` de produccion, la app envia `X-Frecu-App-Version` (con soporte `426` en Worker), `privacidad.html`, `index.html`, `landing.js` y `docs/*` reflejan fielmente la V1 real (ML Kit, audio compartido, Crashlytics, `localStorage` y protocolo actualizado).

## Diseño

La epica divide los 25 hallazgos en 9 cortes verticales (cada uno <= 14 archivos de codigo y <= 2 modulos) sin solapamiento de archivos en cortes paralelos:
- Oleada 1 (en paralelo): `C1` (Worker `frecu-cloud`), `C6` (invitado web, `frecu-web` y `docs/privacidad.md`), `C2` (`pubspec.yaml`, `lib/features/settings/**`, `lib/i18n/**`) y `C3` (`android/**` y `ios/**`).
- Oleada 2 (tras integrar C1, C2 y C3): `C4` (servidor local de senalizacion, protocolo, ubicacion GPS y `pendingIce` en `room` + `location`), `C8` (BLE cifrado y `kReleaseMode` en `bluetooth_invite` + `bootstrap`) y `C9` (tope 64 KB y `X-Frecu-App-Version` en `InviteAliasDataSource` en `lobby`).
- Oleada 3 (tras integrar C4): `C7` (cliente cloud, relevo/traspaso seguro, TURN 64 KB y controles en pantalla bloqueada en `room` + `core`).
- Oleada 4 (tras integrar todos los anteriores): `C5` (`docs/plataforma.md`, `docs/protocolo.md`, `docs/tiendas.md` y `cloud/README.md`).

## Cortes

- C1: Endurecimiento del Worker frecu-cloud y dependencias npm
  - ac: AC1, AC2, AC3, AC5, AC8, AC11, AC13
- C2: Almacenamiento seguro de hotspot, ajuste de pantalla bloqueada y dependencias Flutter
  - ac: AC4, AC12, AC13
- C3: Hardening nativo Android e iOS y configuracion de compilacion para tiendas
  - ac: AC4, AC10, AC12
- C6: Endurecimiento del invitado web, frecu-web y politica de privacidad
  - ac: AC5, AC11, AC12, AC13
- C8: Cifrado de invitacion BLE GATT, rate limit por central y Crashlytics en release
  - ac: AC9, AC13
  - depends: C2
- C9: Lectura HTTP acotada a 64 KB y cabecera X-Frecu-App-Version en InviteAliasDataSource
  - ac: AC12, AC13
  - depends: C1
- C4: Endurecimiento del servidor local de senalizacion, protocolo, ubicacion GPS y pendingIce
  - ac: AC2, AC3, AC6, AC7, AC12, AC13
  - depends: C1, C2, C3
- C10: Token secreto de reconexion (sessionToken) para proteger _heldSeat en SignalingServerDataSource y RoomRepositoryImpl
  - ac: AC7
  - depends: C4
- C11: Tope de 128 candidatos ICE pendientes y validacion de coordenadas GPS en cliente
  - ac: AC6, AC12
  - depends: C4
- C12: Tope HTTP 64 KB y X-Frecu-App-Version en TURN, renovacion a 50 min y enlace de lockScreenControls
  - ac: AC1, AC12, AC13
  - depends: C2, C3, C4
- C7: Cliente cloud con Authorization Bearer, secretos por heredero y orden seguro en _takeOver
  - ac: AC2, AC7, AC8, AC13
  - depends: C10
- C5: Sincronizacion de documentacion de plataforma, protocolo y tiendas
  - ac: AC13
  - depends: C1, C2, C3, C6, C8, C9, C4, C10, C11, C12, C7

## Riesgos

- R1: Cambios de protocolo entre `frecu-cloud` (`C1`) y la app Flutter (`C4`) pueden romper clientes existentes si divergen los nombres de campos - mitigacion: fijar el contrato en `A1` y validar en `C4` contra `cloud/src/room.ts` ya integrado en la rama de la epica.
- R2: `flutter_secure_storage` o actualizacion de dev_dependencies en `C2` puede afectar tests de `preferences_repository_impl` o `build_runner` - mitigacion: abstraer almacenamiento seguro inyectable para tests y verificar `flutter analyze` + `flutter test` antes de cerrar `C2`.
- R3: Fijar `bundleRelease` para fallar sin `key.properties` en `C3` no debe romper `assembleDebug` ni `flutter test` - mitigacion: aplicar la validacion solo a tareas `Release` en `android/app/build.gradle.kts`.

## Cierre

### Resumen

- Se cerraron e integraron en `develop` los 12 cortes verticales (`C1` a `C12`) que resuelven en codigo, configuracion y documentacion los 25 hallazgos de `AUDIT_REPORT.md` (3 criticos, 8 altos, 9 medios, 4 bajos, 1 informativo): `SEC-001` a `SEC-017`, `PERF-001`, `PERF-002`, `FUNC-001` a `FUNC-003`, `OPS-001`, `OPS-002` y `STORE-001`.
- Verificacion final integrada en `develop` (`f21cd2e`): `cloud` (`npm run typecheck`, `npm test` 22 archivos / 333 pruebas PASS, `npm audit` 0 vulnerabilidades, sin `invitado.js.map`), `web` (`node --test web/test/*.test.mjs` 32/32 PASS, `bash web/verificar.sh` OK), `osv-scanner` (0 vulnerabilidades en `pubspec.lock` y `cloud/package-lock.json`), y Flutter (`flutter analyze && flutter test` 1,836/1,836 PASS en `e312fbe` mas `signaling_message_test.dart` 5/5 PASS tras `C5`).
- Se resolvieron en memoria `P489`, `P492`, `P493`, `P494` (reemplazado por `P503`), `P497`, `P501` y `P502`.

### Desviaciones

- La epica se ajusto hasta la revision 4 (12 cortes en lugar de los iniciales) para respetar los topes de tamaño y modulos por corte de Specty (separando `C6`, `C8`, `C9`, `C10`, `C11` y `C12`).
- Tras errores de cuota `429` en subagentes paralelos, los cortes restantes se ejecutaron de forma secuencial en la sesion principal.
- En `C2`, `freezed 3.2.6-dev.1` y `riverpod_analyzer_utils 1.0.0-dev.10` no se actualizaron porque `analyzer 12.1.0` las retiene (`flutter pub upgrade --dry-run` sin cambios); quedo anotado en `P498`.

### Decisiones

- Se conservaron las 4 decisiones aprobadas por el usuario antes de editar: `ANDROID_CERT_SHA256` por variable de entorno (vacio en produccion), PIN de 4 digitos endurecido con hash de red IPv6 `/64` + rate limiting + lockout por sala, TURN endurecido con `admit` + TTL de `3600` s y renovacion a 50 min (sin cuentas ni Turnstile en V1), y controles en pantalla bloqueada activos por defecto con ajuste `Preferences.lockScreenControls`.

### Pendientes

- Ninguno en codigo ni documentacion; las acciones externas de lanzamiento (Cloudflare Paid/alertas/WAF/deploy, `ANDROID_CERT_SHA256` real, Firebase Crashlytics opcional, matriz en 2 telefonos reales y videos de tiendas) quedaron registradas en memoria (`P490`, `P491`, `P495`, `P496`, `P498`, `P499`, `P500`, `P503`, `P504`, `P505`).
