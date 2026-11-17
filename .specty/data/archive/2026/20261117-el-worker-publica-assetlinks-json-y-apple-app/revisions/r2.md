---
kind: standard
epic: 20261117-abrir-la-app-al-tocar-el-enlace-de-la-frecu-si
slice: C1
---

# El Worker publica `assetlinks.json` y `apple-app-site-association` en `/.well-known/`

## Objetivo

El Worker de `join.frecu.app` sirve los dos archivos que asocian el dominio a la app: `/.well-known/assetlinks.json` para los App Links verificados de Android y `/.well-known/apple-app-site-association` para los Universal Links de iOS. Es la parte del servidor de la épica: sin estos archivos, ni Android ni iOS abren la app al tocar el enlace de una frecu.

## Fuera de alcance

- Desplegar el Worker: lo decide el usuario. Queda anotado.
- La huella de Play App Signing (y la de la clave de subida): aún no existen. Queda anotado agregarlas.
- El `intent-filter` de Android y el Associated Domains de iOS (C2), y la lectura del enlace en la app (C3 y C4).
- El formato antiguo de `apple-app-site-association` (`appID` y `paths`, iOS 12 o anterior): la app pide iOS 15.
- Cambiar `wrangler.toml`: `/.well-known/*` no es un asset y ya pasa al Worker.

## Supuestos

- A1: La huella de Play App Signing todavía no existe (la app no está en Play y `android/key.properties` no existe). `assetlinks.json` lleva por ahora la huella SHA-256 de la clave de depuración de este Mac, `C4:B3:CB:95:FC:53:08:90:8E:B6:B6:26:A7:78:AE:EA:76:68:CB:9A:C2:4F:28:A6:DB:7B:77:46:0B:E5:87:64`, leída de `~/.android/debug.keystore`. El usuario lo confirmó.
- A2: El paquete de Android es `com.frecu.frecu` (`android/app/build.gradle.kts`) y el App ID de iOS es `6C8T355C66.com.frecu.frecu` (Team ID y bundle de `ios/Runner.xcodeproj/project.pbxproj`).
- A3: Con el formato `appIDs` y `components` (iOS 13+), `?` es un carácter cualquiera y `*` cero o más. `/??????` cubre el enlace corto (alias de 6 caracteres) y `/j/*` el largo.
- A4: Las rutas fijas (`ROUTES`) se evalúan antes que el enlace corto, así que `.well-known/2` nunca se confunde con un alias. Un `/.well-known/<archivo>` sin asset en `build/public` pasa al Worker, como hoy `/a/<alias>`.

## Criterios de aceptación

- AC1: CUANDO alguien pide `GET /.well-known/assetlinks.json` o `GET /.well-known/apple-app-site-association` al Worker ENTONCES responde `200` con `Content-Type: application/json` y sin redirección: el primero con la relación `delegate_permission/common.handle_all_urls` para `android_app` `com.frecu.frecu` y sus huellas SHA-256, y el segundo con `applinks.details` para `6C8T355C66.com.frecu.frecu` y las rutas `/j/*` y `/??????`. Otro archivo de `/.well-known/` da `404`, y un método que no es `GET` ni `HEAD` da `405`.

## Diseño

- `cloud/src/app_links.ts`:
  - Constantes exportadas `ANDROID_PACKAGE` (`com.frecu.frecu`), `ANDROID_CERT_SHA256` (lista; hoy solo la huella de depuración) e `IOS_APP_ID` (`6C8T355C66.com.frecu.frecu`), y las rutas de iOS (`/j/*`, `/??????`).
  - `wellKnownRoute(request, env, parts)` con la firma de `Route`: si `parts[1]` no es uno de los dos archivos, `undefined` (el Worker responde `404`). Si el método no es `GET` ni `HEAD`, `405` con `Allow: GET`. Si no, el JSON con `Content-Type: application/json`, `Cache-Control: public, max-age=3600` y `X-Content-Type-Options: nosniff`; en `HEAD`, sin cuerpo.
- `cloud/src/index.ts`: solo el import y la entrada `".well-known/2": wellKnownRoute` en `ROUTES`.
- `cloud/README.md`: la ruta en el contrato y, al final, qué hacer tras desplegar (verificar de nuevo en Android) y cuándo cambiar la huella.

## Archivos

- crear cloud/src/app_links.ts — constantes de la app y la ruta `/.well-known/<archivo>` con los dos JSON
- modificar cloud/src/index.ts — el import de `wellKnownRoute` y su entrada en `ROUTES`
- crear cloud/test/app_links.test.ts — pruebas de AC1
- modificar cloud/README.md — contrato de `/.well-known/…` y notas de despliegue y huellas

## Tareas

- [x] T1: El Worker sirve `assetlinks.json` y `apple-app-site-association` en `/.well-known/`
  - files: cloud/src/app_links.ts, cloud/src/index.ts, cloud/test/app_links.test.ts, cloud/README.md
  - ac: AC1
  - verify: cd cloud && npm run typecheck && npm test && npx wrangler deploy --dry-run

## Riesgos

- R1: La huella de depuración deja que una app firmada con la clave de depuración de este Mac reclame los enlaces y lea el código del fragmento — esa clave solo está en este Mac; hay que cambiarla por la de Play App Signing antes de publicar en la tienda (queda anotado).
- R2: Hay cambios en paralelo sobre `cloud/src/index.ts` y `cloud/README.md` — la ruta vive en `cloud/src/app_links.ts`; `index.ts` solo suma un import y una entrada en `ROUTES`, y el README una fila y una sección al final.

## Cierre

### Resumen

El Worker sirve `GET /.well-known/assetlinks.json` (relación `delegate_permission/common.handle_all_urls` para `com.frecu.frecu` con la huella SHA-256 de depuración) y `GET /.well-known/apple-app-site-association` (`applinks.details` para `6C8T355C66.com.frecu.frecu` con `/j/*` y `/??????`) desde `cloud/src/app_links.ts`. Responde `application/json` sin redirección, con `Cache-Control: public, max-age=3600` y `nosniff`; `HEAD` sin cuerpo, `405` a otros métodos y `404` a otros archivos. Verificado con `npm run typecheck`, `npm test` (254 pruebas) y `npx wrangler deploy --dry-run`.

### Desviaciones

- Ninguna.

### Decisiones

- Solo el formato `appIDs` y `components` de `apple-app-site-association` (iOS 13+), porque la app pide iOS 15.
- La prueba compara contra los valores literales (paquete, App ID y huella de depuración) y no contra las constantes de `app_links.ts`, para que sea un contrato y no repita el código.
- El `405` lleva `Allow: GET, HEAD`, con su propia respuesta en `app_links.ts` para no tocar más de `index.ts`.

### Pendientes

- Desplegar el Worker para que Android verifique los App Links e iOS asocie el dominio (P335). Lo decide el usuario.
- Agregar la huella de Play App Signing y quitar la de depuración antes de publicar en Play (P336).
- C2 a C5 de la épica.
