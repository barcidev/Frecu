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
| Compra de Pro: tienda, producto, id de la transacción original o token de compra, vencimiento, entorno (`Production`/`Sandbox`) y última verificación | Que Pro valga en todos los teléfonos de la cuenta y auditar compras de prueba |
| Época de las sesiones (`session_epoch`) | Cerrar todas las sesiones de la cuenta (Apple `consent-revoked`) |
| Si Apple dejó de reenviar al correo de relevo (`email_disabled`) | No contar con ese correo mientras esté desactivado |

Nada de la voz, los mensajes, las frecus ni la ubicación. Borrar la cuenta borra todas sus filas.

El token de Apple se guarda cifrado con AES-256-GCM (`enc1.<iv>.<cifrado>`, `cloud/src/accounts/secret_box.ts`), con una clave derivada de `SESSION_SECRET` por HKDF: quien lea D1 sin los secretos del Worker no puede usarlo. Cambiar `SESSION_SECRET` deja ilegibles los tokens guardados (borrar la cuenta sigue funcionando, pero sin revocar en Apple) y cierra todas las sesiones.

## Sesión

`v1.<datos>.<firma>`: HMAC-SHA256 con `SESSION_SECRET` sobre `{sub, iat, ep}` (id de cuenta, fecha de emisión y época). Vale 90 días desde `iat`, la cuenta debe seguir en D1 y `ep` debe ser su `session_epoch` (las sesiones emitidas antes de la migración 0002, sin `ep`, cuentan como época 0). Subir la época cierra todas las sesiones de la cuenta: lo hace la notificación `consent-revoked` de Apple; borrar la cuenta borra la fila, así que sus sesiones ya no valen (aunque se vuelva a crear con el mismo Google o Apple, el id es otro). No hay botón «cerrar sesión en todos los dispositivos»: si se agrega, basta con `UPDATE accounts SET session_epoch = session_epoch + 1`. Cada `GET /account` devuelve una sesión nueva; la app lee la cuenta al abrir y guarda la nueva, así que solo vuelve a pedir entrar quien no abre la app en 90 días. En el teléfono, la sesión y una copia de la cuenta van en el almacén cifrado del sistema (Keychain / Keystore). El Keychain de iOS sobrevive a desinstalar la app: en el primer arranque de cada instalación (sin la marca `account.installed` en las preferencias normales, que sí se borran) la app borra la sesión guardada, así que reinstalar pide entrar de nuevo.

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
  "storeAccountToken": "1e3d7923-44a5-53ca-969e-da2f29fffec7",
  "pro": {
    "plan": "annual",
    "store": "app_store",
    "expiresAt": "2027-12-03T15:04:05Z",
    "active": true
  }
}
```

`provider`: `google` | `apple`. `email` y `name` pueden ser `null`. `storeAccountToken`: UUID que la app pasa al comprar como `appAccountToken` (StoreKit 2) y `obfuscatedAccountId` (Play) para ligar la compra a la cuenta; sale del SHA-256 de `provider` + `sub`, así que se repite si la persona borra la cuenta y vuelve a entrar con el mismo Google o Apple. `pro` es `null` si la cuenta nunca tuvo Pro; `plan`: `monthly` | `annual` (de `frecu_pro_monthly` / `frecu_pro_annual`); `store`: `app_store` | `play`.

### `POST /auth/google`

Cuerpo `{"idToken": "<JWT de Google>", "nonce": "<nonce en claro>"}`. El Worker verifica la firma con las claves públicas de Google, `iss` (`accounts.google.com` o `https://accounts.google.com`), `aud` ∈ `GOOGLE_CLIENT_IDS` y `exp`. El correo solo se guarda si `email_verified` es verdadero (si no, `email` queda `null`; la sesión se crea igual). Crea o actualiza la cuenta (`provider=google`, `sub`); un correo o nombre ausentes no borran los guardados. Nonce: ver [más abajo](#nonce).

Respuesta 200: `{"session": "<sesión>", "account": {…}}`.

### `POST /auth/apple`

Cuerpo `{"identityToken": "<JWT de Apple>", "authorizationCode": "<código>", "givenName": "Jorge", "familyName": "Palacio", "nonce": "<nonce en claro>"}` (los nombres solo llegan la primera vez; pueden faltar). La app guarda el nombre en el almacén cifrado hasta que el servidor responde, y lo reenvía en el siguiente intento (de la misma persona de Apple) si esa primera llamada falla. El Worker verifica la firma con las claves públicas de Apple, `iss` = `https://appleid.apple.com`, `aud` ∈ `APPLE_CLIENT_IDS` (bundle `app.frecu.movil` en iOS, Services ID en Android) y `exp`. Si hay clave de «Sign in with Apple» configurada, canjea `authorizationCode` por un token de actualización (con `client_id` = `aud` del token; con el Services ID agrega `redirect_uri` = `<origen del Worker>/auth/apple/callback`) y lo guarda para revocarlo al borrar la cuenta; si el canje falla, la sesión se crea igual.

Respuesta 200: igual que Google.

### Nonce

La app genera un nonce aleatorio (32 bytes) por inicio de sesión, manda su SHA-256 en hex a Apple (`nonce` de `sign_in_with_apple`) o a Google (`nonce` de `GoogleSignIn.initialize`, que llega a Credential Manager en Android y a `GIDSignIn` en iOS) y el valor en claro al Worker. Si el token trae `nonce`, el Worker exige que sea el SHA-256 del valor en claro (401 `invalid_token` si falta o no coincide). Un token sin `nonce` (versiones anteriores de la app) se acepta mientras `REQUIRE_SIGNIN_NONCE` no sea `"1"`. En Apple la app manda además un `state` aleatorio y descarta una respuesta con otro `state` (en Android vuelve por el navegador).

`google_sign_in` 7 solo acepta el nonce en `initialize`, que se llama una vez por arranque: todos los inicios con Google de un mismo arranque comparten nonce. Sigue cumpliendo su fin (un token copiado de otro lado no trae el valor en claro), pero no es de un solo uso.

**Antes de poner `REQUIRE_SIGNIN_NONCE = "1"`**: comprobar en un iPhone y un Android reales que los tokens de Google y Apple traen `nonce` (basta con que entrar funcione en staging con la variable en `"1"`).

### `POST /auth/apple/notifications`

Notificaciones servidor a servidor de Sign in with Apple. Apple manda `{"payload": "<JWT>"}` firmado con las mismas claves que el `identityToken` (JWKS de Apple), `iss` = `https://appleid.apple.com`, `aud` ∈ `APPLE_CLIENT_IDS`, sin `exp` (se rechaza un `iat` de más de 7 días) y el evento en el claim `events` (JSON en texto: `type`, `sub`, `email`…):

| `type` | Qué hace el Worker |
| --- | --- |
| `account-delete` | Borra la cuenta de Apple con ese `sub` y sus compras |
| `consent-revoked` | Sube `session_epoch` (cierra todas las sesiones) y olvida el token de Apple; la cuenta y su Pro siguen, y vuelve a valer al entrar de nuevo |
| `email-disabled` | Marca `email_disabled = 1` |
| `email-enabled` | Marca `email_disabled = 0` y guarda el correo que mande Apple |

Responde 200 `{}` también si la cuenta no existe o el tipo es desconocido; 401 `invalid_token` si la firma, el `aud` o la fecha no valen. No pasa por `AUTH_LIMITER` (la llama Apple y va firmada).

URL a registrar en el portal de Apple (Certificates, Identifiers & Profiles › Identifiers › `app.frecu.movil` › Sign in with Apple › Configure › «Server-to-Server Notification Endpoint», y lo mismo en el Services ID de Android): `https://join.frecu.app/auth/apple/notifications`.

### `POST /auth/apple/callback`

Retorno del flujo web de Apple en Android (`response_mode=form_post`). Responde 307 a `intent://callback?<parámetros del formulario>#Intent;package=app.frecu.movil;scheme=signinwithapple;end` (formato del paquete `sign_in_with_apple`). No crea sesión: la app recibe el código y llama a `POST /auth/apple`.

### `GET /account`

Con `X-Frecu-Session`. Responde `{"session": "<sesión nueva>", "account": {…}}`; la app reemplaza la suya por la nueva. La cuenta y sus compras se leen en un solo `batch` de D1.

Antes de responder, el Worker vuelve a consultar la tienda (como mucho 2 compras por llamada; `updated_at` es la última consulta):

- **Pro vigente:** si su última verificación tiene más de 24 h. Así un reembolso o una revocación quitan el Pro en un día como mucho: en iOS `revocationDate` adelanta el vencimiento; en Play una suscripción `EXPIRED` (revocada), `ON_HOLD` o `PAUSED` vence ya aunque `expiryTime` siga en el futuro; si la tienda ya no reconoce la compra (404/410), deja de dar Pro.
- **Pro vencido** (la compra de vencimiento más lejano), para ver renovaciones, con esperas crecientes: cada hora los dos primeros días, cada día hasta el mes, cada semana hasta el año y nunca después.

Si la tienda falla, responde con lo guardado y reintenta en la próxima llamada.

Un reembolso de Google Play sin revocar la suscripción no quita el Pro (Google la deja vigente hasta el final del periodo). Los avisos de las tiendas (abajo) adelantan todo esto a segundos; la reconsulta diaria queda como respaldo si un aviso se pierde.

### Avisos de las tiendas

Del aviso solo se toma el id de la compra; su estado se vuelve a pedir a la API de la tienda, así que un aviso falso no da ni quita Pro. Responden 200 aunque la compra no esté ligada (la tienda no reintenta) y 502 si la tienda no contesta (sí reintenta). Una misma compra no se consulta dos veces en menos de 10 s.

- `POST /store/apple/notifications`: App Store Server Notifications v2 (`{"signedPayload"}`: `REFUND`, `REVOKE`, `DID_RENEW`, `EXPIRED`…). Solo consulta compras que ya están en alguna cuenta. En App Store Connect › Frecu › Información de la app › Notificaciones del servidor de App Store: versión 2, la misma URL `https://join.frecu.app/store/apple/notifications` en producción y en sandbox.
- `POST /store/google/notifications`: notificaciones en tiempo real de Google Play (suscripciones y compras anuladas) por un envío push **autenticado** de Pub/Sub: cada envío trae un token OIDC firmado por Google para la cuenta de servicio `PLAY_RTDN_SERVICE_ACCOUNT`, con la URL de la ruta como audiencia; si no, 401. No hay secreto compartido. Un token de compra nuevo enlazado (`linkedPurchaseToken`) a una compra guardada, como una resuscripción o un cambio de plan, se liga a la misma cuenta. Configuración en Google Cloud (proyecto `frecu-516818`): tema `play-rtdn`; a `google-play-developer-notifications@system.gserviceaccount.com` el rol «Publicador de Pub/Sub» en el tema; suscripción **push** `play-rtdn-worker` con extremo `https://join.frecu.app/store/google/notifications`, autenticación activada con la cuenta de servicio `frecu-worker-play@frecu-516818.iam.gserviceaccount.com` y audiencia igual al extremo y vencimiento «Nunca vence» (con el de 31 días se borra sola si no hay ventas). La política de Palyris «Uso compartido restringido por dominio» impide dar el rol a la cuenta de Google Play: se puso el proyecto en «Predeterminado administrado por Google», se dio el rol y se volvió a «Heredar política» (el rol se queda; para volver a editar los permisos del tema hay que repetir la excepción). En Play Console › Monetizar con Play › Configuración de monetización: tema `projects/frecu-516818/topics/play-rtdn`, suscripciones y compras anuladas, y «Enviar notificación de prueba».

### `DELETE /account`

Con `X-Frecu-Session`. Revoca el token de Apple si lo hay, borra la cuenta y sus compras. Responde 204. La suscripción no se cancela: eso se hace en la tienda.

### `POST /pro/link`

Con `X-Frecu-Session`. Cuerpo:

- iOS: `{"platform": "ios", "productId": "frecu_pro_annual", "transactionId": "2000000…"}` (el `purchaseID` de `in_app_purchase`).
- Android: `{"platform": "android", "productId": "frecu_pro_monthly", "purchaseToken": "…"}` (`verificationData.serverVerificationData`).

El Worker consulta App Store Server API (`GET /inApps/v1/subscriptions/{transactionId}`, producción y luego sandbox) o Google Play Developer API (`purchases.subscriptionsv2.get`), comprueba el producto y el paquete y, si la compra trae la cuenta con que se hizo (`appAccountToken` en iOS, `externalAccountIdentifiers.obfuscatedExternalAccountId` en Play), que sea el `storeAccountToken` de esta cuenta (si no, 409 `taken` con `hint: null`; las compras sin ese dato, hechas sin sesión o con versiones anteriores, valen igual). Guarda la compra en la cuenta usando como clave el `originalTransactionId` (iOS) o el `purchaseToken` (Android, también el `linkedPurchaseToken` si lo hay). Si la clave ya pertenece a otra cuenta responde 409 `taken` (`hint` es `null` si esa cuenta no tiene correo). Si la compra venció, se guarda igual con `active: false`. El producto que vale es el que confirma la tienda (un cambio de mensual a anual se refleja); un `productId` que no sea de Frecu Pro, en el cuerpo o en la tienda, responde 422. En iOS un reembolso (`revocationDate`) adelanta el vencimiento; en Android una compra pendiente de pago responde 422.

Respuesta 200: `{"account": {…}}`.

La comprobación del dueño y el guardado van en un solo `batch` de D1 (una transacción): si alguna de las claves ya es de otra cuenta, no se guarda ninguna.

**Compras de prueba.** Se guarda el entorno de cada compra (`environment`: `Sandbox` si respondió la API de sandbox de Apple o si Play trae `testPurchase`; si no, `Production`) y se anota en los logs del Worker al ligar una de prueba. No se rechazan: App Review compra en sandbox contra el servidor de producción y rechazarlas haría fallar la revisión. Para auditar: `SELECT * FROM purchases WHERE environment = 'Sandbox'`.

**En la app.** Con sesión, comprar pasa `storeAccountToken` a la tienda. Cada compra se vincula una sola vez: la app recuerda la última confirmada (cuenta + compra) y no la vuelve a mandar en cada arranque, y dos avisos seguidos de la misma compra (la última guardada y la restauración silenciosa de Play al abrir) hacen una sola llamada. Al entrar con cuenta (o al abrir con sesión sin compra guardada), la app pide a la tienda las compras que ya conoce: en iOS con StoreKit 2 (`Transaction.currentEntitlements`, sin pedir la cuenta de Apple), así un Pro comprado con una versión anterior se liga sin tocar «Restaurar»; en Android Play ya se restaura en silencio al abrir.

### Abrir una frecu por internet

`GET /rooms/<id>/host` (WebSocket) lleva además `X-Frecu-Session`. Si la sala todavía no tiene anfitrión registrado (frecu nueva) y `REQUIRE_HOST_ACCOUNT = "1"`, el Worker exige una sesión válida y responde 401 `{"error": "no_session"}` antes del upgrade si falta (503 `not_configured` si el Worker no tiene `SESSION_SECRET`). Las reconexiones y traspasos (sala con secreto ya guardado) no la piden.

## Configuración del Worker

Variables (`wrangler.toml`):

- `GOOGLE_CLIENT_IDS`: ids de cliente OAuth aceptados en `aud`, separados por coma (el «Web» que la app usa como `serverClientId` y el de iOS).
- `APPLE_CLIENT_IDS`: `app.frecu.movil` y el Services ID de Android, separados por coma.
- `APPLE_TEAM_ID`: `44YB79XJL7`.
- `APPLE_BUNDLE_ID`: `app.frecu.movil`. `ANDROID_PACKAGE`: `app.frecu.movil`.
- `PLAY_RTDN_SERVICE_ACCOUNT`: `frecu-worker-play@frecu-516818.iam.gserviceaccount.com`, la cuenta con que Pub/Sub firma los [avisos de Google Play](#avisos-de-las-tiendas). Sin ella, `/store/google/notifications` responde 503.
- `REQUIRE_HOST_ACCOUNT`: `"1"` para exigir cuenta al abrir por internet.
- `REQUIRE_SIGNIN_NONCE` (opcional): `"1"` para rechazar tokens de Google y Apple sin `nonce` (ver [Nonce](#nonce)).

Secretos (`npx wrangler secret put …` desde `cloud/`):

- `SESSION_SECRET`: 32 bytes aleatorios en base64 para firmar sesiones.
- `APPLE_SIGNIN_KEY_ID`, `APPLE_SIGNIN_PRIVATE_KEY`: clave «Sign in with Apple» (.p8) para canjear y revocar tokens.
- `APPLE_IAP_KEY_ID`, `APPLE_IAP_ISSUER_ID`, `APPLE_IAP_PRIVATE_KEY`: clave de compras dentro de la app (App Store Connect › Usuarios y acceso › Integraciones).
- `GOOGLE_PLAY_SERVICE_ACCOUNT`: JSON de la cuenta de servicio con acceso a la API de Google Play Developer.

Base de datos: `npx wrangler d1 create frecu-accounts`, copiar el `database_id` en `wrangler.toml` y aplicar `npx wrangler d1 migrations apply frecu-accounts --remote` (incluye `0002_sessions_purchases.sql`: `session_epoch`, `email_disabled` y `purchases.environment`, y `0003_purchases_lookup.sql`: índice para los avisos de las tiendas; aplicarlas **antes** de desplegar el Worker que las usa). Staging usa su propia base, `frecu-accounts-staging` (lo mismo con `--env staging`).

## Configuración de la app

`--dart-define` al compilar (además de `FRECU_CLOUD_URL`):

- `GOOGLE_SERVER_CLIENT_ID`: cliente OAuth «Web» de Google Cloud (el `aud` de los tokens).
- `GOOGLE_IOS_CLIENT_ID`: cliente OAuth «iOS» (su id invertido va como esquema de URL, vía `ios/Flutter/GoogleSignIn.xcconfig`).
- `APPLE_SERVICE_ID`: Services ID para Apple en Android.

Sin `FRECU_CLOUD_URL` la app no ofrece cuentas. Sin los ids de un proveedor, ese botón no aparece.

Los valores de producción (no son secretos: viajan dentro de la app) están en `config/produccion.json`. Compilar con `--dart-define-from-file=config/produccion.json`, por ejemplo `flutter build ipa --release --dart-define-from-file=config/produccion.json`. El id invertido del cliente iOS va en `ios/Flutter/GoogleSignIn.xcconfig`.

Google Cloud (proyecto `frecu-516818`) tiene además clientes OAuth «Android» para `app.frecu.movil`, uno por huella SHA-1: firma de Play (actual, anterior y poscuántica), clave de subida y clave de depuración. No se configuran en ninguna parte: Google los usa para reconocer la app.

## Borrar la cuenta sin la app

La forma directa es la app: Ajustes › Cuenta › Borrar cuenta (también tras reinstalarla y volver a entrar con el mismo Google o Apple). Sin la app, la persona escribe a contacto@frecu.app y se borra en 30 días. Para identificarla:

- **Google, o Apple con su correo real:** el correo del remitente coincide con el de la cuenta en D1.
- **Apple con «Ocultar mi correo»:** D1 solo tiene el correo de relevo (`…@privaterelay.appleid.com`), que nunca coincide con el remitente. Se le pide que indique ese correo de relevo (iPhone: Ajustes › [su nombre] › Iniciar sesión con Apple › Frecu; o appleid.apple.com) y, para comprobar que es suyo, se le escribe **a ese correo de relevo** pidiendo que confirme respondiendo: Apple lo reenvía a su buzón real. Para poder escribir al relevo hay que registrar `frecu.app` (y `contacto@frecu.app`) como origen en Certificates, Identifiers & Profiles › Services › Sign in with Apple for Email Communication. Si deja de usar su Apple ID con Frecu (mismo menú › «Dejar de usar el ID de Apple»), llega `consent-revoked` y se cierran sus sesiones, pero los datos siguen hasta que confirme por el relevo o borre desde la app.
- Si Apple avisó `email-disabled` (`email_disabled = 1`), el relevo no reenvía: pedirle que lo reactive o que borre desde la app.
