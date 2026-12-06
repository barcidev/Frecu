# Cuentas con Google y Apple

Prototipo aprobado el 2026-12-05: [`docs/diseno/prototipo/cuenta.html`](diseno/prototipo/cuenta.html).

## Decisiones

- **Opcional.** Las frecus locales, unirse (también por internet o desde el navegador) y el SOS funcionan sin cuenta.
- **Dónde se ofrece:** paso 02/04 de la bienvenida (con «Ahora no»), la pantalla Pro, la hoja que aparece al encender «Permitir internet» sin sesión y la sección «Cuenta» de Ajustes (entrar, cerrar sesión, borrar cuenta).
- **Proveedores:** Google y Apple en las dos plataformas, del mismo tamaño. En iOS va primero Apple; en Android, Google. Apple en Android usa el flujo web de Apple (Services ID) con retorno por el Worker.
- **Frecu Pro ligado a la cuenta.** Comprar sin cuenta sigue posible (Pro queda en la tienda, como antes). Con sesión, la app manda la compra al Worker, que la valida con Apple o Google y la guarda en la cuenta: Pro vale en iPhone y Android. Una compra solo pertenece a una cuenta.
- **Por internet, el anfitrión necesita cuenta.** Solo al **abrir** una frecu nueva en la nube; el traspaso y la reconexión del anfitrión siguen como antes.
- **Servidor propio:** el Worker `cloud/` (join.frecu.app) con Cloudflare D1. Sin Firebase Auth.

## Datos que se guardan (D1)

| Dato | Para qué |
| --- | --- |
| `provider` + `sub` (id de la cuenta de Google o Apple) | Reconocer la cuenta |
| Correo (o el de relevo de Apple) | Mostrarlo en la app y avisar si una compra ya está en otra cuenta (enmascarado) |
| Nombre | Mostrarlo en la app y sugerir el nombre visible |
| Token de actualización de Apple, cifrado (y el `client_id` con que se emitió) | Revocar el acceso de Apple al borrar la cuenta (exigido por Apple) |
| Compra de Pro: tienda, producto, id de la transacción original o token de compra, vencimiento | Que Pro valga en todos los teléfonos de la cuenta |

Nada de la voz, los mensajes, las frecus ni la ubicación. Borrar la cuenta borra todas sus filas.

El token de Apple se guarda cifrado con AES-256-GCM (`enc1.<iv>.<cifrado>`, `cloud/src/accounts/secret_box.ts`), con una clave derivada de `SESSION_SECRET` por HKDF: quien lea D1 sin los secretos del Worker no puede usarlo. Cambiar `SESSION_SECRET` deja ilegibles los tokens guardados (borrar la cuenta sigue funcionando, pero sin revocar en Apple) y cierra todas las sesiones.

## Sesión

`v1.<datos>.<firma>`: HMAC-SHA256 con `SESSION_SECRET` sobre `{sub, iat}` (id de cuenta y fecha de emisión). Vale 90 días desde `iat` y la cuenta debe seguir en D1. Cada `GET /account` devuelve una sesión nueva; la app lee la cuenta al abrir y guarda la nueva, así que solo vuelve a pedir entrar quien no abre la app en 90 días. En el teléfono, la sesión y una copia de la cuenta van en el almacén cifrado del sistema (Keychain / Keystore).

## API del Worker

Base: `FRECU_CLOUD_URL` (producción `https://join.frecu.app`). JSON en ambos sentidos. Todas las respuestas llevan `Cache-Control: no-store`. Las rutas autenticadas llevan la cabecera `X-Frecu-Session: <sesión>` (la cabecera `Authorization` ya la usa el secreto de la sala).

Errores: cuerpo `{"error": "<código>"}` con estos códigos:

| HTTP | `error` | Significa |
| --- | --- | --- |
| 400 | `bad_request` | Cuerpo o parámetros inválidos |
| 401 | `invalid_token` | Token de Google/Apple inválido, vencido o de otra app |
| 401 | `no_session` | Falta la sesión, es inválida, venció (90 días) o la cuenta ya no existe |
| 409 | `taken` | La compra ya pertenece a otra cuenta (`hint`: correo enmascarado, p. ej. `j•••@icloud.com`) |
| 422 | `invalid_receipt` | La tienda no reconoce la compra o no es de Frecu Pro |
| 429 | `rate_limited` | Demasiadas solicitudes |
| 503 | `not_configured` | Falta un secreto o variable en el Worker |
| 502 | `store_unavailable` | Apple o Google no respondieron |

### Objeto `account`

```json
{
  "id": "acc_3f9a…",
  "provider": "google",
  "email": "jorge.p@gmail.com",
  "name": "Jorge Palacio",
  "pro": {
    "plan": "annual",
    "store": "app_store",
    "expiresAt": "2027-12-03T15:04:05Z",
    "active": true
  }
}
```

`provider`: `google` | `apple`. `email` y `name` pueden ser `null`. `pro` es `null` si la cuenta nunca tuvo Pro; `plan`: `monthly` | `annual` (de `frecu_pro_monthly` / `frecu_pro_annual`); `store`: `app_store` | `play`.

### `POST /auth/google`

Cuerpo `{"idToken": "<JWT de Google>"}`. El Worker verifica la firma con las claves públicas de Google, `iss` (`accounts.google.com` o `https://accounts.google.com`), `aud` ∈ `GOOGLE_CLIENT_IDS` y `exp`. El correo solo se guarda si `email_verified` es verdadero (si no, `email` queda `null`; la sesión se crea igual). Crea o actualiza la cuenta (`provider=google`, `sub`); un correo o nombre ausentes no borran los guardados.

Respuesta 200: `{"session": "<sesión>", "account": {…}}`.

### `POST /auth/apple`

Cuerpo `{"identityToken": "<JWT de Apple>", "authorizationCode": "<código>", "givenName": "Jorge", "familyName": "Palacio"}` (los nombres solo llegan la primera vez; pueden faltar). El Worker verifica la firma con las claves públicas de Apple, `iss` = `https://appleid.apple.com`, `aud` ∈ `APPLE_CLIENT_IDS` (bundle `app.frecu.movil` en iOS, Services ID en Android) y `exp`. Si hay clave de «Sign in with Apple» configurada, canjea `authorizationCode` por un token de actualización (con `client_id` = `aud` del token; con el Services ID agrega `redirect_uri` = `<origen del Worker>/auth/apple/callback`) y lo guarda para revocarlo al borrar la cuenta; si el canje falla, la sesión se crea igual.

Respuesta 200: igual que Google.

### `POST /auth/apple/callback`

Retorno del flujo web de Apple en Android (`response_mode=form_post`). Responde 307 a `intent://callback?<parámetros del formulario>#Intent;package=app.frecu.movil;scheme=signinwithapple;end` (formato del paquete `sign_in_with_apple`). No crea sesión: la app recibe el código y llama a `POST /auth/apple`.

### `GET /account`

Con `X-Frecu-Session`. Responde `{"session": "<sesión nueva>", "account": {…}}`; la app reemplaza la suya por la nueva. Si el Pro guardado venció, el Worker vuelve a consultar la tienda antes de responder (renovaciones), como mucho una vez por hora por compra; si la tienda falla, responde con lo guardado.

### `DELETE /account`

Con `X-Frecu-Session`. Revoca el token de Apple si lo hay, borra la cuenta y sus compras. Responde 204. La suscripción no se cancela: eso se hace en la tienda.

### `POST /pro/link`

Con `X-Frecu-Session`. Cuerpo:

- iOS: `{"platform": "ios", "productId": "frecu_pro_annual", "transactionId": "2000000…"}` (el `purchaseID` de `in_app_purchase`).
- Android: `{"platform": "android", "productId": "frecu_pro_monthly", "purchaseToken": "…"}` (`verificationData.serverVerificationData`).

El Worker consulta App Store Server API (`GET /inApps/v1/subscriptions/{transactionId}`, producción y luego sandbox) o Google Play Developer API (`purchases.subscriptionsv2.get`), comprueba el producto y el paquete, y guarda la compra en la cuenta usando como clave el `originalTransactionId` (iOS) o el `purchaseToken` (Android, también el `linkedPurchaseToken` si lo hay). Si la clave ya pertenece a otra cuenta responde 409 `taken` (`hint` es `null` si esa cuenta no tiene correo). Si la compra venció, se guarda igual con `active: false`. El producto que vale es el que confirma la tienda (un cambio de mensual a anual se refleja); un `productId` que no sea de Frecu Pro, en el cuerpo o en la tienda, responde 422. En iOS un reembolso (`revocationDate`) adelanta el vencimiento; en Android una compra pendiente de pago responde 422.

Respuesta 200: `{"account": {…}}`.

### Abrir una frecu por internet

`GET /rooms/<id>/host` (WebSocket) lleva además `X-Frecu-Session`. Si la sala todavía no tiene anfitrión registrado (frecu nueva) y `REQUIRE_HOST_ACCOUNT = "1"`, el Worker exige una sesión válida y responde 401 `{"error": "no_session"}` antes del upgrade si falta (503 `not_configured` si el Worker no tiene `SESSION_SECRET`). Las reconexiones y traspasos (sala con secreto ya guardado) no la piden.

## Configuración del Worker

Variables (`wrangler.toml`):

- `GOOGLE_CLIENT_IDS`: ids de cliente OAuth aceptados en `aud`, separados por coma (el «Web» que la app usa como `serverClientId` y el de iOS).
- `APPLE_CLIENT_IDS`: `app.frecu.movil` y el Services ID de Android, separados por coma.
- `APPLE_TEAM_ID`: `44YB79XJL7`.
- `APPLE_BUNDLE_ID`: `app.frecu.movil`. `ANDROID_PACKAGE`: `app.frecu.movil`.
- `REQUIRE_HOST_ACCOUNT`: `"1"` para exigir cuenta al abrir por internet.

Secretos (`npx wrangler secret put …` desde `cloud/`):

- `SESSION_SECRET`: 32 bytes aleatorios en base64 para firmar sesiones.
- `APPLE_SIGNIN_KEY_ID`, `APPLE_SIGNIN_PRIVATE_KEY`: clave «Sign in with Apple» (.p8) para canjear y revocar tokens.
- `APPLE_IAP_KEY_ID`, `APPLE_IAP_ISSUER_ID`, `APPLE_IAP_PRIVATE_KEY`: clave de compras dentro de la app (App Store Connect › Usuarios y acceso › Integraciones).
- `GOOGLE_PLAY_SERVICE_ACCOUNT`: JSON de la cuenta de servicio con acceso a la API de Google Play Developer.

Base de datos: `npx wrangler d1 create frecu-accounts`, copiar el `database_id` en `wrangler.toml` y aplicar `npx wrangler d1 migrations apply frecu-accounts --remote`. Staging usa su propia base, `frecu-accounts-staging` (lo mismo con `--env staging`).

## Configuración de la app

`--dart-define` al compilar (además de `FRECU_CLOUD_URL`):

- `GOOGLE_SERVER_CLIENT_ID`: cliente OAuth «Web» de Google Cloud (el `aud` de los tokens).
- `GOOGLE_IOS_CLIENT_ID`: cliente OAuth «iOS» (su id invertido va como esquema de URL, vía `ios/Flutter/GoogleSignIn.xcconfig`).
- `APPLE_SERVICE_ID`: Services ID para Apple en Android.

Sin `FRECU_CLOUD_URL` la app no ofrece cuentas. Sin los ids de un proveedor, ese botón no aparece.

Los valores de producción (no son secretos: viajan dentro de la app) están en `config/produccion.json`. Compilar con `--dart-define-from-file=config/produccion.json`, por ejemplo `flutter build ipa --release --dart-define-from-file=config/produccion.json`. El id invertido del cliente iOS va en `ios/Flutter/GoogleSignIn.xcconfig`.

Google Cloud (proyecto `frecu-516818`) tiene además clientes OAuth «Android» para `app.frecu.movil`, uno por huella SHA-1: firma de Play (actual, anterior y poscuántica), clave de subida y clave de depuración. No se configuran en ninguna parte: Google los usa para reconocer la app.
