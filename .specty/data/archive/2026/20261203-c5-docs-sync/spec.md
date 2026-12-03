---
kind: standard
epic: 20261203-auditoria-v1-correcciones
slice: C5
---

# Sincronizacion de documentacion de plataforma, protocolo y tiendas

## Objetivo

Sincronizar la documentacion tecnica y operativa del repositorio (`docs/plataforma.md`, `docs/protocolo.md`, `docs/tiendas.md` y `cloud/README.md`) con todos los endurecimientos aplicados en los cortes `C1` a `C12` de la auditoria v1.0 (`OPS-002` y `STORE-001`).

## Fuera de alcance

- Cambios de codigo fuente o configuracion (`wrangler.toml`, Dart, Kotlin, Swift, TypeScript).
- Modificar `docs/privacidad.md` o `web/public/privacidad.html` (ya sincronizados y verificados en `C6`).
- Acciones externas en Cloudflare Dashboard, Google Play Console, App Store Connect o Firebase Console.

## Supuestos

- A1: Los contratos de `C1`-`C12` ya integrados en `develop` son la fuente de verdad para limites, encabezados, sobres JSON, variables de entorno y permisos documentados.
- A2: `P494` (configurar la huella real de Play App Signing en `ANDROID_CERT_SHA256`) sigue siendo una accion externa pendiente y se mantendra anotada en `### Pendientes` y memoria al cerrar la epica.

## Criterios de aceptación

- AC1: CUANDO se revisa `docs/plataforma.md` ENTONCES refleja `PERMISSION_BLUETOOTH=1` en el Podfile de iOS, recoleccion de Crashlytics solo con `kReleaseMode` (`shouldCollectCrashReports()`), `android:allowBackup="false"`, `android:requireDeviceUnlock="true"` en HCE NFC, almacenamiento seguro de zona Wi-Fi (`flutter_secure_storage`) y el ajuste `lockScreenControls` en la notificacion Android.
  - test: manual
- AC2: CUANDO se revisa `docs/tiendas.md` ENTONCES menciona Google ML Kit (`mobile_scanner`) en Seguridad de los datos de Play, refleja que el build release de Android falla con `GradleException` sin `android/key.properties`, y refleja que `ITSAppUsesNonExemptEncryption = false` ya esta declarado en `Info.plist`.
  - test: manual
- AC3: CUANDO se revisa `docs/protocolo.md` ENTONCES documenta el handshake BLE cifrado (`nonce` + PBKDF2-HMAC-SHA256 + prueba HMAC + Encrypt-then-MAC), `sessionToken` en `join`/`welcome`, limites de WebSocket (`16` sin `join`, `64 KB`, `60 msg/s`, `displayName` <= 20), validacion de `position`, cooldowns de `quick_message`/`sos`, reglas de `host_probe`, `Authorization: Bearer`, `X-Frecu-App-Version`, sobres `admit`/`successors`/`handover`/`open.w`, secretos individuales por heredero y TTL TURN de 1 h con renovacion cada 50 min, conservando las referencias a `welcome` y `note`.
  - test: manual
- AC4: CUANDO se revisa `cloud/README.md` ENTONCES documenta `Authorization: Bearer <secret>` (sin `?secret=`), `X-Frecu-App-Version` / `MIN_APP_VERSION` (`426`), `ROOM_LIMITER` (`20/60 s`) y `ALIAS_LIMITER` (`30/60 s`), `admit` antes de `/turn`, `TURN_TTL_SECONDS = 3600` (1 h) con renovacion cada 50 min en app y web, `open.k` por red `/64`, `open.w`, bloqueo por sala (`15/60 s -> 30 s`), `GET /healthz`, cache breve de `404`/alias, `ANDROID_CERT_SHA256` por variable de entorno, `ALLOW_DIAG` (`data-debug="1"`), `[env.staging]` y `workers_dev = false`.
  - test: manual

## Archivos

- modificar docs/plataforma.md — alinear Bluetooth iOS, Crashlytics `kReleaseMode`, backup, HCE NFC, almacenamiento seguro y controles en pantalla bloqueada
- modificar docs/tiendas.md — documentar ML Kit, fallo release sin `key.properties` e `ITSAppUsesNonExemptEncryption` en `Info.plist`
- modificar docs/protocolo.md — documentar BLE cifrado, `sessionToken`, limites WS, validaciones, `Bearer`, sobres `admit`/`successors`/`handover`/`open.w` y TURN 1 h
- modificar cloud/README.md — alinear contrato del Worker, limites, `healthz`, staging, `ANDROID_CERT_SHA256`, `ALLOW_DIAG` y renovacion TURN

## Tareas

- [x] T1: Actualizar `docs/plataforma.md`, `docs/tiendas.md`, `docs/protocolo.md` y `cloud/README.md` y verificar integridad de privacidad y contrato
  - files: docs/plataforma.md, docs/tiendas.md, docs/protocolo.md, cloud/README.md
  - ac: AC1, AC2, AC3, AC4
  - verify: python3 web/generar_privacidad.py --comprobar && grep -q 'welcome' docs/protocolo.md && grep -q 'note' docs/protocolo.md

## Cierre

### Resumen

- Se sincronizo `docs/plataforma.md` con `PERMISSION_BLUETOOTH=1` en `ios/Podfile`, Crashlytics solo con `kReleaseMode` (`shouldCollectCrashReports()`), `android:allowBackup="false"`, `android:requireDeviceUnlock="true"` y `FrecuNfcHostService.uninstall()`, almacenamiento seguro de zona Wi-Fi (`flutter_secure_storage`) y ajuste `Preferences.lockScreenControls`.
- Se sincronizo `docs/tiendas.md` con la referencia a `web/public/privacidad.html`, mencion de Google ML Kit (`mobile_scanner`) en Play Data Safety, fallo explicito `GradleException` en release sin `android/key.properties` e `ITSAppUsesNonExemptEncryption = false` ya declarado en `ios/Runner/Info.plist`.
- Se sincronizo `docs/protocolo.md` con el handshake BLE cifrado (`nonce` + PBKDF2-HMAC-SHA256 + prueba HMAC + Encrypt-then-MAC), `sessionToken` aditivo en `join`/`welcome`, limites de WebSocket, validacion de `position`, cooldowns de `quick_message`/`sos`, reglas de `host_probe`, `Authorization: Bearer`, `X-Frecu-App-Version`, sobres `admit`/`successors`/`handover`/`open.w`, secretos individuales por heredero, loopback previo a `openRelay` y TURN de 1 h renovado cada 50 min.
- Se sincronizo `cloud/README.md` con `Authorization: Bearer`, `MIN_APP_VERSION` (`426`), `ROOM_LIMITER`/`ALIAS_LIMITER`, `admit` previo a `/turn`, `TURN_TTL_SECONDS = 3600` con renovacion cada 50 min, `open.k` por red `/64`, `open.w`, bloqueo por sala, `GET /healthz`, `/invitado.html` -> `404`, `ANDROID_CERT_SHA256` por variable de entorno, `ALLOW_DIAG`, `[env.staging]` y `workers_dev = false`.
- Se marco resuelto `P493` (implementado en `C6`) y `P502` (documentacion `C5`).

### Desviaciones

- Ninguna.

### Decisiones

- Se mantuvo `docs/privacidad.md` sin cambios para preservar la paridad exacta verificada con `python3 web/generar_privacidad.py --comprobar`.

### Pendientes

- Configurar `ANDROID_CERT_SHA256` con la huella SHA-256 real de Play App Signing en `cloud/wrangler.toml` antes del despliegue final a produccion (reemplaza `P494`, accion externa fuera del repositorio).
