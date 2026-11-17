---
kind: epic
---

# Abrir la app al tocar el enlace de la frecu si está instalada

## Objetivo

Si quien recibe el enlace de una frecu por internet (`join.frecu.app/7KQ2X9#4827` o el largo `join.frecu.app/j/<id>#c=…`) tiene Frecu instalada, al tocarlo se abre la app en la tarjeta «Frecu encontrada» de esa frecu, no el navegador. Sin la app, el enlace sigue abriendo el invitado web como hoy. Para eso, Android usa App Links verificados, iOS usa Universal Links, y el Worker publica los archivos que los asocian a `join.frecu.app`.

## Fuera de alcance

- Desplegar el Worker: lo decide el usuario. Hasta entonces, el enlace sigue abriendo el navegador.
- Crear la clave de subida de Android o sacar la huella de Play App Signing: la app aún no está en Play (`docs/tiendas.md`).
- El invitado web, su botón «¿Tienes Frecu? Abrir en la app», las metas Open Graph y el texto que comparte la app: los ve otro cambio en paralelo.
- Que el escáner QR de la app lea enlaces https: sigue leyendo `frecu://join`.
- Asociar `workers.dev` o `frecu.app/unirse`: solo se asocia `join.frecu.app`.
- Probar en teléfonos reales e instalar compilaciones: queda anotado.

## Supuestos

- A1: La huella de Play App Signing todavía no existe, porque la clave de subida está pendiente según `docs/tiendas.md` y `android/key.properties` no existe. Por eso `assetlinks.json` lleva por ahora la huella SHA-256 de la clave de depuración de este Mac (`C4:B3:CB:95:…:87:64`). Esa clave firma hoy todas las compilaciones de Android, también las release sin `key.properties`. La huella de Play se agrega cuando exista.
- A2: El Team ID de Apple es `6C8T355C66` y el bundle es `com.frecu.frecu`, según `ios/Runner.xcodeproj/project.pbxproj`. El App ID de los Universal Links es `6C8T355C66.com.frecu.frecu`.
- A3: El fragmento (`#c=…` o `#4827`) llega a la app. Android lo deja en `Intent.getDataString()` e iOS en `NSUserActivity.webpageURL`. `app_links` 7.2.2 los entrega completos en `uriLinkStream`, también con escenas (`UIScene`) y también el enlace que abrió la app.
  - impacto: alto
- A4: La app se compila con `FRECU_CLOUD_URL=https://join.frecu.app`, así que el host del punto de encuentro es el mismo que se asocia. Sin punto de encuentro, la app ignora los enlaces https.
- A5: Los alias son como en la épica del enlace corto: 6 caracteres de `23456789ABCDEFGHJKMNPQRSTUVWXYZ`, sin importar las mayúsculas. El código va en el fragmento, solo dígitos (`#4827`, quizá seguido de `&…`) o como `c=`. El enlace largo lleva `#c=…&n=…&name=…`.
- A6: Las rutas fijas de `join.frecu.app` que no son invitaciones (`/a/…`, `/rooms/…`, los archivos del invitado) nunca tienen la forma `/j/…` ni un solo segmento de 6 caracteres. Por eso las rutas `/j/*` y `/??????` no se llevan otras páginas a la app.

## Criterios de aceptación

- AC1: CUANDO alguien pide `GET /.well-known/assetlinks.json` o `GET /.well-known/apple-app-site-association` al Worker ENTONCES responde `200` con `Content-Type: application/json` y sin redirección: el primero con la relación `delegate_permission/common.handle_all_urls` para `android_app` `com.frecu.frecu` y sus huellas SHA-256, y el segundo con `applinks.details` para `6C8T355C66.com.frecu.frecu` y las rutas `/j/*` y `/??????`. Otro archivo de `/.well-known/` da `404`, y un método que no es `GET` ni `HEAD` da `405`.
- AC2: CUANDO se compila la app ENTONCES Android declara en `MainActivity` un `intent-filter` `VIEW` con `autoVerify="true"`, `BROWSABLE`, `https`, `join.frecu.app`, `pathPrefix="/j/"` y `pathPattern="/......"`, aparte del de `frecu://join`. iOS declara `com.apple.developer.associated-domains` con `applinks:join.frecu.app` en `Runner.entitlements`.
- AC3: CUANDO llega a la app el enlace largo `https://<host del punto de encuentro>/j/<id>#c=<código>&n=<semitono>&name=<nombre>` sin frecu activa ENTONCES el inicio abre la tarjeta «Frecu encontrada» con ese nombre y esa nota, como un QR leído y sin consultar la red, y Unirme entra por internet con ese id y ese código.
- AC4: CUANDO llega el enlace corto `https://<host>/<alias>#<código>` (también con `#c=<código>` o el alias en minúsculas) ENTONCES la app pide `GET /a/<ALIAS>` al punto de encuentro, sin el código. Abre la tarjeta con el id real de la sala, el nombre y la nota que da el Worker, y el código del fragmento.
- AC5: CUANDO el enlace https no se puede abrir ENTONCES el inicio no abre la tarjeta y avisa con un toast: «Esa frecu ya no está al aire.» si el Worker responde `404` o algo que no es una frecu; «No se pudo abrir el enlace. Revisa que tengas internet.» sin conexión, con otro estado o sin respuesta en 5 s; y «Al enlace le falta el código de la frecu.» si le falta el código o su id o alias no son válidos.
- AC6: CUANDO llega un enlace https de otro host, o la app no tiene punto de encuentro ENTONCES no abre nada y no consulta la red. `frecu://join?…` sigue abriendo su tarjeta como hoy, y con una frecu activa todo enlace se ignora como hoy.
- AC7: CUANDO, con el Worker desplegado, alguien con Frecu instalada toca el enlace de una frecu en un chat, en Android 12+ y en iPhone, ENTONCES se abre la app en la tarjeta de esa frecu y no el navegador. Sin la app, se abre el invitado web como hoy.
  - test: manual

## Diseño

- **Worker (`cloud/src/app_links.ts`):**
  - Constantes: `ANDROID_PACKAGE`, `ANDROID_CERT_SHA256` (hoy la huella de depuración) y `IOS_APP_ID`.
  - `wellKnownRoute(request, env, parts)` sirve `assetlinks.json` y `apple-app-site-association` como JSON, con `Cache-Control: public, max-age=3600` y `X-Content-Type-Options: nosniff`, sin tocar los assets.
  - En `cloud/src/index.ts`, solo se suma la entrada `".well-known/2"` en `ROUTES` y su import.
  - `/.well-known/*` no es un asset, así que pasa al Worker sin cambiar `wrangler.toml`.
- **Android:** un `intent-filter` nuevo con `android:autoVerify="true"`: `VIEW`, `DEFAULT`, `BROWSABLE`, `scheme="https"`, `host="join.frecu.app"`, `pathPrefix="/j/"` y `pathPattern="/......"` (6 caracteres cualesquiera; `pathAdvancedPattern` exige API 31). El de `frecu://join` y el de NFC siguen igual.
- **iOS:** `com.apple.developer.associated-domains` = `["applinks:join.frecu.app"]` en `Runner.entitlements`, que usan Debug, Release y Profile. La firma automática activa Associated Domains en el App ID. `app_links` ya atiende `continueUserActivity`, también con escenas.
- **App (Dart, `lib/features/lobby/`):**
  - `CloudConfig.aliasInfo(alias)` da `<base>/a/<alias>`. `CloudConfig.isOwnLink(uri)` dice si `uri` es `http(s)` del mismo host que el punto de encuentro. Sin punto de encuentro, es falso.
  - `InviteLinksDataSource({links, config})` deja pasar `frecu://join` como hoy y, además, los enlaces con `config.isOwnLink`. El provider le pasa `cloudConfigProvider`.
  - Contrato de dominio `InviteAliasLookup.resolve({alias, accessCode})` → `Result<RoomInvite>`. Un alias libre o una respuesta que no es una frecu dan `Failure.hostUnreachable()`. Sin conexión, otro estado o pasados 5 s, `Failure.network()`.
  - `InviteAliasDataSource` implementa el contrato con `HttpClient`, `GET /a/<alias>` y espera de 5 s, como `TurnCredentialsDataSource`. Lee `{room, name?, n?}` y arma la invitación por internet: `host` vacío, `port` 0, `roomId` e `internetId` = `room`, y la nota y el nombre si son válidos.
  - Caso de uso `ResolveInviteLink` (`UseCase<String, Uri>`): convierte el enlace en la invitación `frecu://join?…` que ya lee la tarjeta (`ScanQrRoute(invite:)`).
    - `frecu://…` pasa tal cual.
    - `/j/<id>` lee el fragmento con `Uri.splitQueryString` y arma un `RoomInvite`, sin red.
    - `/<alias>` normaliza el alias a mayúsculas, saca el código del fragmento y llama a `InviteAliasLookup`.
    - Sin código, o con un id o alias inválidos: `Failure.invalidAccessCode()`.
    - La URI sale de `BuildInviteQr.buildUri`.
  - Providers nuevos con `@riverpod` en `resolve_invite_link_provider.dart`: `inviteAliasLookup` y `resolveInviteLink`.
  - `LobbyPage._onLink` espera `ResolveInviteLink`. Después vuelve a comprobar `mounted` y que no haya frecu activa. Si sale bien, empuja `ScanQrRoute(invite:)`. Si falla, muestra `showFrToast` con `FrToast.drawn(icon: FrIcons.alert)` y el texto de `t.lobby.join.link`:
    - `hostUnreachable` → `offAir`.
    - `network` → `unreachable`.
    - Lo demás → `missingCode`.
  - Textos nuevos `lobby.join.link.{offAir, unreachable, missingCode}` en es y en (slang).

## Cortes

- C1: El Worker publica `assetlinks.json` y `apple-app-site-association` en `/.well-known/`
  - ac: AC1
- C2: Android e iOS asocian `join.frecu.app` a la app (`intent-filter` con `autoVerify` y Associated Domains)
  - ac: AC2
- C3: Resolver el enlace https en la invitación `frecu://join` (caso de uso, alias por `/a/<alias>` y `CloudConfig`)
  - ac: AC3, AC4, AC5
- C4: El inicio abre la tarjeta del enlace https o avisa por qué no
  - ac: AC3, AC4, AC5, AC6
  - depends: C3
- C5: Probar en teléfonos reales con el Worker desplegado
  - ac: AC7
  - depends: C1, C2, C4

## Riesgos

- R1: Publicar la huella de depuración deja que una app firmada con la clave de depuración de este Mac reclame los enlaces y lea el código del fragmento. Mitigación: esa clave solo está en este Mac. Hay que cambiarla por la de Play App Signing (y la de subida, si se reparten compilaciones fuera de Play) antes de publicar en la tienda. Queda anotado.
- R2: Sin desplegar el Worker, Android no verifica los App Links e iOS no asocia el dominio, así que el enlace sigue abriendo el navegador. Mitigación: anotarlo. Tras desplegar, reinstalar la app o ejecutar `adb shell pm verify-app-links --re-verify com.frecu.frecu`. iOS lee el archivo por la CDN de Apple, que puede tardar en actualizarse.
- R3: En iOS, escribir el enlace en Safari o tocarlo dentro de la propia página de `join.frecu.app` no abre la app; es regla de Apple. Si la persona eligió «abrir en Safari», iOS lo recuerda. Mitigación: el invitado web sigue ofreciendo «Abrir en la app» con `frecu://join`.
- R4: Hay otro cambio en paralelo sobre `cloud/src/index.ts`. Mitigación: las rutas nuevas viven en `cloud/src/app_links.ts`, e `index.ts` solo suma una entrada en `ROUTES` y un import.

## Cierre

### Resumen

Tocar el enlace https de una frecu (`join.frecu.app/j/<id>#c=…` o el corto `join.frecu.app/<alias>#<código>`) abre Frecu, si está instalada, en la tarjeta «Frecu encontrada», y no el navegador. En cinco cortes: el Worker publica `assetlinks.json` y `apple-app-site-association` (C1); Android declara el `intent-filter` verificable e iOS los Associated Domains (C2); el caso de uso `ResolveInviteLink` convierte el enlace en la invitación `frecu://join`, con el alias resuelto por `GET /a/<alias>` sin el código (C3); el inicio abre la tarjeta o avisa por qué no (C4); y se probó en teléfonos con el Worker desplegado (C5). El Worker se desplegó el 2026-11-17 (versión f10c04d9) con permiso del usuario.

### Desviaciones (respecto al plan)

- `InviteAliasLookup` lleva también `bool get isAvailable`, porque el lint `one_member_abstracts` rechaza un contrato de un solo método y Specty no admite `// ignore:` (C3).
- `InviteLinksDataSource` recibe `CloudConfig? config` en lugar de llevar el valor por defecto en la firma, para que la prueba aprobada no dispare `avoid_redundant_argument_values` (C4).
- C5 no probó el iPhone: el iPhone 15 Pro no estaba disponible. AC7 quedó verificado solo en Android.

### Decisiones

- El usuario confirmó usar por ahora la huella SHA-256 de la clave de depuración de este Mac en `assetlinks.json` (A1), porque aún no hay clave de subida ni Play App Signing.
- Las rutas asociadas son `/j/*` y `/??????`; las demás rutas de `join.frecu.app` siguen abriendo el navegador (comprobado en el Samsung).

### Pendientes

- P353: probar los Universal Links en el iPhone, que necesitan Associated Domains activado en el App ID (P338).
- P354: la vista previa en Mensajes y Telegram, y al compartir con «Compartir enlace» de la app.
- P336: cambiar la huella de depuración por la de Play App Signing (y la de subida) antes de publicar en Play.
