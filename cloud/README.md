# Frecu en internet (Cloudflare)

Punto de encuentro para el modo internet de Frecu. Es un Worker de Cloudflare
con un Durable Object por sala que hace de **relé en estrella** entre el
anfitrión y sus invitados. El anfitrión sigue siendo la autoridad de la frecu
(valida el código, asigna ids, enruta); aquí no se guarda nada más que el
SHA-256 del secreto del anfitrión. No hay servidor propio que mantener.

## Contrato

| Ruta | Qué hace |
| --- | --- |
| `GET /rooms/<id>/host?term=<n>` (WebSocket) | El primero que llega reclama la sala enviando el secreto en la cabecera `Authorization: Bearer <s>` (nunca en `?secret=`, que se rechaza). Comparación en tiempo constante con `crypto.subtle.timingSafeEqual`. Valida `Origin` y aplica `ROOM_LIMITER` (20/60 s). Secreto no autorizado → `403`. Solo acepta `term <= current + 1` y bloquea desplazar a un anfitrión vivo sin un sobre `handover` previo. En un relevo válido rota el secreto al hash del sucesor, reemplaza la conexión anterior (`4000`) y cierra a sus invitados (`1012`); con un turno menor que el vigente → `409`. `term` es opcional (entero >= 1; sin él cuenta como 0; mal formado → `400`). Con `REQUIRE_HOST_ACCOUNT = "1"`, abrir una sala nueva exige además `X-Frecu-Session` válida (si no → `401 {"error":"no_session"}`; ver [Cuentas y Frecu Pro](#cuentas-y-frecu-pro)). |
| `GET /rooms/<id>/guest` (WebSocket) | Valida `Origin` y aplica `ROOM_LIMITER` (20/60 s). Sin anfitrión conectado → `404`. Pausa por intentos fallidos (cierres del anfitrión a invitados sin `admit`): 5 en 60 s desde una misma red (IPv4 exacta o /64 de IPv6) pausan esa red 30 s, y 15 en 60 s en total pausan la sala 30 s; la pausa se aplica al `join` (cierre `4029`), no al upgrade, y no alcanza a quien vuelve con el `peerId` y el `sessionToken` de un `welcome` anterior (la sala guarda su hash al ver pasar ese `welcome`). Máximo 16 invitados con `join` a la vez y 16 sockets sin `join` (`503`). El socket no ocupa plaza ni se anuncia al anfitrión (`open`) hasta su primer mensaje, que debe ser un `join` (si no, `1008`; si ya no hay plaza, `1013`); sin `join` en 10 s se cierra (`1008`). Responde solo `{"type":"beat"}` con `{"type":"beat_ack"}`, sin despertar a la sala. |
| `POST /rooms/<id>/turn` | Credenciales TURN de Cloudflare Realtime como `{"iceServers":[…]}`, más `stun:stun.cloudflare.com:3478`, que vencen en `TURN_TTL_SECONDS` (`900` = 15 min; timeout `AbortSignal.timeout(4000)`; ver [TURN solo para miembros](#turn-solo-para-miembros)). Solo para el anfitrión vigente o un invitado admitido explícitamente con `{"t":"admit","c":…}`: la IP (`CF-Connecting-IP`) debe ser de la red de ese WebSocket abierto (IPv4 exacta o prefijo /64 en IPv6; si no → `403`). Más de 10 peticiones por minuto desde la misma red —IPv4 exacta o /64 de IPv6— (`TURN_LIMITER`) → `429`. Cuota por sala: (anfitrión + invitados admitidos + 1) × 12 credenciales en la última hora (204 con 16 invitados); agotada → `429` con `Retry-After` hasta que se libere una. Sin anfitrión → `404`. |
| `GET /.well-known/assetlinks.json` y `GET /.well-known/apple-app-site-association` | Asocian el dominio a la app (App Links de Android y Universal Links de iOS para `/j/*` y `/??????`): JSON (`application/json`) sin redirección, con `Cache-Control: public, max-age=3600`. Otro archivo → `404`; un método que no sea `GET` ni `HEAD` → `405`. Ver [Abrir la app desde el enlace](#abrir-la-app-desde-el-enlace). |
| `GET /a/<alias>` | Limitado por `ALIAS_LIMITER` (30/60 s). Datos públicos de la frecu que tiene el alias: `{"room":"<id>","name":…,"n":…}` (`name` y `n` solo si el anfitrión mandó `room_info`), con `Cache-Control: no-store` y nunca el código. Alias libre → `404` con caché corta (`max-age=10`); mal formado → `400`. No importan las mayúsculas. |
| `GET /<alias>` | Limitado por `ALIAS_LIMITER` (30/60 s) y caché breve de 5 s mediante Cache API. Enlace corto (`join.frecu.app/7KQ2X9#4827`): la página del invitado, con su CSP, el `<title>` y las metas Open Graph de la vista previa (`og:title` «<nombre> · <nota>», como «Ruta del domingo · Mi₅»; `og:description` fija; `og:image` `https://frecu.app/og.png` seguida de `og:image:type` `image/png`, `og:image:width` `1200` y `og:image:height` `630`; `twitter:card` `summary_large_image`), escapados. Si el alias está libre, se sirve igual con el título «Frecu». Las rutas fijas (`j`, `a`, `rooms`, `healthz`) se evalúan antes. |
| `GET /j/<id>` | Página del invitado web (`build/public/invitado.html`) con su CSP y `Cache-Control: public, max-age=300`. El acceso directo a `/invitado.html` devuelve `404` vía `run_worker_first`. Lleva la misma vista previa que el enlace corto con el título fijo «Frecu» (el servidor no ve ni el nombre ni el código, que van en el fragmento), sin el id de sala. Lee `#c=…&n=…&name=…` en el navegador, muestra la invitación (nombre recordado, «Entrar a la frecu») y ofrece «¿Tienes Frecu? Abrir en la app» hacia `frecu://join?x=<id>&c=…`. |
| `GET /healthz` | Comprobación de salud del Worker (`200`). |

Todas las respuestas incluyen HSTS y `X-Content-Type-Options: nosniff`. Si la cabecera `X-Frecu-App-Version` es menor que `MIN_APP_VERSION` (en `[vars]`), el Worker responde `426 Upgrade Required`.

`<id>` son 32 caracteres hexadecimales en minúscula (128 bits); otro formato →
`400`. `<alias>` son 6 caracteres de `23456789ABCDEFGHJKMNPQRSTUVWXYZ` (sin 0,
O, 1, I ni L), elegidos al azar con `crypto.getRandomValues`.

Alias: mientras la frecu está al aire, tiene uno reservado en el Durable Object
`Alias` (uno por alias, `idFromName(alias)`, `src/alias.ts`). Se reserva al
conectar el anfitrión, probando otro al azar si choca (hasta 8 veces); el
anfitrión que reconecta o el sucesor de un traspaso reciben el mismo. Se libera
cuando la frecu se cierra: al vencer la gracia sin sucesor, al caer un
anfitrión sin turno o en la limpieza por inactividad.

Sobres entre el Durable Object y el anfitrión (JSON de texto):

- Al anfitrión: `{"t":"open","c":"…","k":"…","w":true}` (nuevo invitado; `k`
  es el hash de red `n ?? k` -IPv4 exacta o prefijo IPv6 `/64`- y `w: true` se
  incluye solo cuando el socket trae cabecera `Origin` web),
  `{"t":"msg","c":"…","d":"…"}` (texto del invitado tal cual) y
  `{"t":"close","c":"…"}` (el invitado se fue).
- Al anfitrión, al conectar: `{"t":"alias","alias":"7KQ2X9"}` (el alias de su
  frecu; si no se pudo reservar, no llega; evita escrituras SQLite redundantes).
- Del anfitrión: `{"t":"msg","c":"…","d":"…"}` (se entrega `d` tal cual a ese
  invitado), `{"t":"close","c":"…"}` (se cierra a ese invitado),
  `{"t":"admit","c":"…"}` (marca al invitado como admitido tras `welcome` para
  habilitarle `POST /turn`), `{"t":"successors","hashes":["<sha256>",…]}`
  (hasta 16 hashes SHA-256 de secretos individuales de herederos válidos en caso
  de caída), `{"t":"handover","nextTerm":2,"nextHash":"<sha256>"}` (autoriza el
  relevo voluntario con anfitrión vivo) y
  `{"t":"room_info","name":"…","n":16}` (datos públicos para `/a/<alias>` y la
  vista previa; no se reenvía ni reescribe SQLite si no cambió: el nombre se
  recorta a 60 caracteres y `n` vale de 0 a 23, lo demás se descarta). Los
  mensajes de contrato están en `test/fixtures/protocolo/alias.json` y
  `room_info.json`.

Los invitados nunca se hablan entre sí. Si el anfitrión se desconecta sin
turno (app anterior), se cierra a todos los invitados (código `1001`). Si se
conectó con turno, la frecu admite traspaso: los invitados siguen abiertos
durante la gracia (10 s) y reciben `{"t":"host_lost"}`; el sucesor la toma
conectándose como anfitrión con su secreto de relevo individual en
`Authorization: Bearer` (cuyo hash SHA-256 fue registrado vía `successors` o
`handover`) y `term = current + 1`, y los invitados vuelven a entrar por su
socket. Si nadie la toma en la gracia, se cierra a los invitados (`1001`). Mensajes de más de 64 KB o
binarios cierran al invitado (`1009` / `1003`). Una sala sin anfitrión durante
24 h olvida su secreto.

El código de la frecu viaja en el fragmento de `/j/<id>#c=…` o de
`/<alias>#<código>`: el navegador no lo manda al servidor, así que no llega a
los registros del Worker.

## TURN solo para miembros

- **Pertenencia y admisión:** al aceptar cada WebSocket (anfitrión e invitado),
  el Durable Object guarda en su `Attachment` solo hashes cortos (16 hex de
  SHA-256), nunca la IP en claro: `k`, el de la IP exacta; `n`, el de su red
  (también enviado en `open.k` como `n ?? k`); y `f`, su familia (4 o 6). La red
  (`src/ip.ts`) es la IPv4 exacta o, en IPv6, el prefijo /64, porque un teléfono
  rota sus direcciones temporales dentro de él; antes de cortarlo se normaliza
  la forma (`::`, mayúsculas, ceros a la izquierda, zona `%…`) y una IPv4
  mapeada (`::ffff:a.b.c.d`) cuenta como IPv4. `POST /turn` solo pide
  credenciales a Cloudflare si la red de la petición corresponde al anfitrión
  vigente (o sucesor tras un traspaso) o a un invitado abierto que ya fue
  marcado como `admitted` por el anfitrión mediante `{"t":"admit","c":…}`.
- **Registro del `403`:** cada uno deja un `console.warn` con la familia de la
  petición y si la sala tiene sockets de la otra familia, sin la IP (`TURN
  negado: … (petición IPv4; la sala tiene sockets IPv6: sí)`). Sirve para medir
  a los miembros que abren el socket por una familia y piden TURN por la otra
  (IPv4↔IPv6), que la regla no cubre; esos se quedan con el STUN de Cloudflare.
- **Vida corta y timeout:** `TURN_TTL_SECONDS` en `[vars]` de `wrangler.toml`
  (`900` = 15 min; sin ella o inválida, también 15 min; `src/turn.ts` la acota
  entre 60 s y 24 h y aplica `AbortSignal.timeout(4000)` al API de Cloudflare
  Realtime). No se puede bajar de 12 min sin cambiar antes la app y el
  invitado web, que renuevan cada 10 min: los enlaces que se creen después
  usarían credenciales vencidas.
- **Límites por IP/red:** `TURN_LIMITER` (`10` por `60 s`), `ROOM_LIMITER` (`20`
  por `60 s` en upgrades `/rooms/<id>/host|guest`) y `ALIAS_LIMITER` (`30` por
  `60 s` en `/a/<alias>` y `/<alias>`). Se comprueban antes de despertar a la
  sala; pasado el límite responden `429` con `Retry-After: 60`. La clave es la
  red (`ipNetwork(ip).key`), también en `TURN_LIMITER`: rotar la IPv6 dentro
  del /64 no da más peticiones.
- **Cuota por sala:** el Durable Object entrega como mucho
  (anfitrión + invitados admitidos + 1) × 12 credenciales en la última hora
  (`TURN_GRANTS_PER_MEMBER`, `src/room.ts`): 24 con el anfitrión solo, 204 con
  16 invitados. Cada persona pide al entrar, en cada `welcome` y cada 10 min
  (6 por hora), así que caben unas 5 reconexiones por persona y hora. Agotada, `429` con
  `Retry-After` hasta que venza la entrega más vieja que hace falta; la app
  sigue con las credenciales que tenía.
- **Quién pide y cuándo:** la app instalada pide tras el `welcome` (cuando el
  anfitrión ya envió `admit`) y renueva cada **10 min**
  (`turnRenewalInterval`). El invitado web también pide al recibir el `welcome`
  (`LazyIceServers` en `guest/mesh.ts`), repite una vez a 1 s si recibe `403`, y
  renueva cada **10 min** y tras `rejoined` actualizando `mesh` y `share`.

### Corte de compatibilidad

Al desplegar esta versión:

- El endpoint `/rooms/<id>/host` exige `Authorization: Bearer <secret>` y
  rechaza `?secret=`; las apps anteriores reciben `401` o `426` según
  `MIN_APP_VERSION`.
- Un anfitrión conectado desde antes (su socket hibernado no guardó el hash)
  recibe `403` en `/turn` hasta que reconecte su relé; un invitado sin `admit`
  del anfitrión también recibe `403` y sigue con el STUN de Cloudflare.
- Las credenciales nuevas vencen en 15 min (`900` s) y se renuevan
  automáticamente cada 10 min tanto en la app Flutter como en el invitado web.

## Página del invitado web

Quien abre el enlace de una frecu por internet entra desde el navegador
(prototipo `docs/diseno/prototipo/invitado-web.html`). Es TypeScript sin
framework de UI:

- `guest/`: el código (`invitado.ts`, `invite.ts`, `i18n.ts`), su HTML, su CSS
  y `_headers` (CSP y caché de los assets).
- `npm run build` arma `build/public/` (no se versiona): copia lo de `guest/`,
  copia de `../web/public/` el motor del prototipo (`vendor/`), las fuentes
  (`fonts/`, con su licencia OFL), `fuentes.css` y `favicon.svg`, y empaqueta
  `guest/invitado.ts` con esbuild **sin sourcemap** (`invitado.js.map` no se
  genera ni publica). `wrangler dev` y `wrangler deploy` lo corren solos
  (`[build]` en `wrangler.toml`). La política de privacidad del sitio se genera
  desde `../docs/privacidad.md` con `python3 web/generar_privacidad.py`.
- `wrangler.toml` sirve `build/public/` como assets; `/rooms/*`, `/j/*`,
  `/invitado.html` y `/healthz` pasan siempre por el Worker (`run_worker_first`).
  `/j/<id>` valida el id y responde `invitado.html` con `script-src 'self'`
  (sin scripts en línea) y nada de terceros; `/invitado.html` devuelve `404`.
  Cuando `ALLOW_DIAG = "1"` (solo en `[env.staging]` o `localhost`), el Worker
  inyecta `data-debug="1"` en `<html>`.
- Por el enlace corto (`/<alias>#4827` o `#c=4827`, el alias sin importar
  mayúsculas), la página pide `/a/<alias>` y entra con el `room` real, el
  nombre y la nota que da el Worker; con `404` muestra «Esta frecu no está al
  aire». Su «Compartir enlace» comparte solo la URL (`navigator.share({url})`,
  o la copia sin hoja del sistema), sin texto alrededor, para que el chat arme
  la vista previa: por alias, `https://join.frecu.app/<alias>#<código>`; por
  `/j/<id>`, el enlace largo de la página.

- `relay=1` (**solo para pruebas de consumo, habilitado únicamente con
  `data-debug="1"` / staging / `localhost`**): obliga a que todos los
  enlaces WebRTC del invitado (voz y audio compartido) usen solo candidatos del
  relé TURN (`iceTransportPolicy: 'relay'`), para medir el peor caso de datos.
  En producción (`ALLOW_DIAG = "0"`) se ignora. Va en el fragmento o en la
  consulta: `/<alias>#4827&relay=1`, `/j/<id>#c=4827&relay=1`. Deja una
  línea en la consola y una etiqueta «relay» discreta abajo a la izquierda. La
  app tiene su equivalente con `--dart-define=FRECU_FORCE_RELAY=true`.

- `diag=1` (**solo para pruebas reales, habilitado únicamente con
  `data-debug="1"` / staging / `localhost`**): registro de diagnóstico en el
  propio navegador (`guest/diag.ts`, con guardado diferido de 2 s en
  `localStorage`). En producción (`ALLOW_DIAG = "0"`) se ignora. Va en la
  consulta, antes del fragmento: `https://staging-join.frecu.app/<alias>?diag=1#4827`
  o `/j/<id>?diag=1#c=…`. Queda activo en ese navegador para las próximas cargas
  (marca `frecu.diag` en `localStorage`); también se activa con
  `localStorage.setItem('frecu.diag','1')` y se apaga con `frecuDiag.off()`.
  Apagado no cambia nada ni escribe nada.
  - Guarda líneas `<hora ISO con ms> <evento> clave=valor …` en `localStorage`
    bajo `frecu.diag.log`, con tope de 1,5 MB (descarta lo más viejo).
  - Leerlo desde la consola (en Android, `chrome://inspect`; en iPhone, Safari
    > Desarrollo): `copy(frecuDiag.dump())` o `frecuDiag.dump()`. Si la página
    ya no está en la frecu, sirve igual: `localStorage.getItem('frecu.diag.log')`.
    Borrarlo: `frecuDiag.clear()`.
  - Eventos: `diag_on`, `ws_open`/`ws_close` (código)/`ws_error`, `phase`
    (fase y reconexión), `welcome`, `peer_joined`/`peer_left`, `signal`
    (offer/answer), `suspended`, `rejoined`, `turn` (código HTTP y ms),
    `pc_new`/`pc_state` (cada enlace de voz `mesh#n` o de audio compartido
    `share#n`), `end`, `error`/`rejection`, `online`/`offline`, `visibility`,
    `net`, `pagehide`.
  - Muestreo cada 10 s (cada 2 s mientras alguien habla): `snap` (fase,
    personas, quién habla, enlaces, latido: `beats`, `pings`,
    `beatAckAgoMs`, `pongAgoMs`, `msgAgoMs`, visibilidad, `online`, tipo de
    red, micrófono) y una línea `pc` por enlace: estados, par de candidatos
    (`relay/udp->srflx`, sin direcciones), `rttMs` y, del audio entrante,
    `in.level`, `in.jitterMs`, `in.jbMs` (retardo medio del jitter buffer),
    `in.lost`, `in.pkts`, `in.concealedPct` (muestras ocultadas sin contar
    los silencios por DTX: con PTT suelto da 0), `in.concealedAllPct` (con
    ellos), `in.silentConcealed`, `in.cuts` (cortes audibles),
    `in.decel`/`in.accel`, `in.bytes` e `in.kbps`; del saliente `out.*` y
    `remoteIn.*`.
  - Sin datos personales: ni nombres, ni código, ni IPs, ni ubicación; los ids
    van recortados a 6 caracteres.


```bash
npm install
npm test          # build y pruebas en el runtime de Workers (Miniflare)
npm run typecheck # Worker e invitado (guest/tsconfig.json)
npm run dev       # Worker local en http://localhost:8787
```

Si cambias `wrangler.toml`, regenera los tipos con `npx wrangler types`.

## Despliegue

1. **Crear una cuenta de Cloudflare** (gratis) en <https://dash.cloudflare.com/sign-up>.
   Esto lo hace la persona dueña del proyecto.
2. Iniciar sesión desde esta carpeta:

   ```bash
   npx wrangler login
   ```

3. **Crear la clave TURN** en el panel: *Realtime → TURN Server → Create*.
   Copia el **Turn Token ID** y el **API Token** que muestra (el token solo se
   ve una vez).
4. Guardarlos como secretos del Worker:

   ```bash
   npx wrangler secret put TURN_KEY_ID
   ```

   ```bash
   npx wrangler secret put TURN_KEY
   ```

   (`TURN_KEY_ID` = Turn Token ID, `TURN_KEY` = API Token.)
5. Publicar:

   ```bash
   npx wrangler deploy
   ```

   El Worker se sirve únicamente en `https://join.frecu.app` (`routes` con
   `custom_domain = true`): `workers_dev = false` y `preview_urls = false`
   desactivan las URLs públicas de `workers.dev` y Preview URLs para no evadir
   el WAF ni el rate limiting del dominio principal. Para pruebas previas existe
   el entorno `[env.staging]` en `https://staging-join.frecu.app`
   (`npx wrangler deploy --env staging`, con `ALLOW_DIAG = "1"` y la huella
   Android de depuración). El Durable Object usa SQLite; para producción se
   recomienda el plan Workers Paid (USD 5/mes) con alertas y WAF configurados en
   el panel de Cloudflare.

## Cuentas y Frecu Pro

Inicio de sesión con Google y Apple, cuentas en Cloudflare D1, validación de
compras de Frecu Pro y el requisito de cuenta para abrir una frecu nueva por
internet. El contrato completo (rutas `/auth/google`, `/auth/apple`,
`/auth/apple/callback`, `/auth/apple/notifications`, `GET|DELETE /account`,
`/pro/link`, errores, objeto `account`) está en
[`docs/cuentas.md`](../docs/cuentas.md).

Código en `src/accounts/` (`routes.ts` enruta; `session.ts`, `jwt.ts`,
`google.ts`, `apple.ts`, `store_apple.ts`, `store_google.ts`, `db.ts`) y
esquema en `migrations/` (`0001_accounts.sql`, `0002_sessions_purchases.sql`).
Las rutas pasan por `AUTH_LIMITER` (20/60 s por red/IP; salvo
`/auth/apple/notifications`, que llama Apple firmada) y responden siempre con `Cache-Control: no-store`. El
Durable Object `Room` llama a `accountFromRequest` para exigir
`X-Frecu-Session` al abrir una frecu nueva cuando `REQUIRE_HOST_ACCOUNT = "1"`.

Configuración (una vez por entorno; con `--env staging` para staging):

1. Crear la base y pegar su `database_id` en `[[d1_databases]]` de
   `wrangler.toml` (hoy tiene un marcador de ceros):

   ```bash
   npx wrangler d1 create frecu-accounts
   ```

   (Staging usa su propia base `frecu-accounts-staging` en
   `[[env.staging.d1_databases]]`.)
2. Aplicar las migraciones:

   ```bash
   npx wrangler d1 migrations apply frecu-accounts --remote
   ```

3. Guardar los secretos (ninguno está en `[secrets] required`: sin ellos, la
   ruta que los necesita responde `503 not_configured`):
   - `SESSION_SECRET`: `openssl rand -base64 32`. Sin él no hay inicio de
     sesión ni se puede abrir una frecu nueva por internet.
   - `APPLE_SIGNIN_KEY_ID` y `APPLE_SIGNIN_PRIVATE_KEY` (contenido del `.p8`):
     canje y revocación de tokens de Apple.
   - `APPLE_IAP_KEY_ID`, `APPLE_IAP_ISSUER_ID` y `APPLE_IAP_PRIVATE_KEY`:
     App Store Server API.
   - `GOOGLE_PLAY_SERVICE_ACCOUNT`: el JSON completo de la cuenta de servicio
     con acceso a la Google Play Developer API.

   ```bash
   npx wrangler secret put SESSION_SECRET
   ```

4. Completar las variables de `wrangler.toml`: `GOOGLE_CLIENT_IDS` (vacío hasta
   crear los clientes OAuth) y el Services ID de Apple en `APPLE_CLIENT_IDS`.

Orden de despliegue: con `REQUIRE_HOST_ACCOUNT = "1"`, la app que no manda
`X-Frecu-Session` ya no puede abrir frecus **nuevas** por internet (las
reconexiones y traspasos siguen). Publicar el Worker con los pasos 1–3 hechos
y cuando la versión de la app con cuentas esté en las tiendas, o dejar
`REQUIRE_HOST_ACCOUNT = "0"` mientras tanto.

En las pruebas (`vitest.config.ts`) la D1 local recibe las migraciones en
`test/apply-migrations.ts`, `REQUIRE_HOST_ACCOUNT` vale `"0"` y
`test/accounts_host.test.ts` lo activa por sala.

## Pasar la URL a la app

La app toma la URL al compilar; sin ella el modo internet queda apagado y solo
funciona la red local:

```bash
flutter run --dart-define=FRECU_CLOUD_URL=https://join.frecu.app
```

Lo mismo para `flutter build apk` / `flutter build ipa`. Para probar contra
staging usa `https://staging-join.frecu.app`.

## Abrir la app desde el enlace

`src/app_links.ts` publica los dos archivos de `/.well-known/` con los que
tocar `join.frecu.app/j/<id>#…` o `join.frecu.app/<alias>#…` abre Frecu, si
está instalada, en vez del navegador:

- `assetlinks.json` (Android): paquete `app.frecu.movil` y las huellas SHA-256
  leídas de la variable de entorno `ANDROID_CERT_SHA256` (separadas por coma).
  En producción (`[vars]`) va la huella de Play App Signing (*Play Console →
  Protegido con Play → Firma de apps*); añade la de la clave de subida solo si
  se distribuyen APK fuera de Play. La huella de depuración del
  Mac vive únicamente en `[env.staging.vars]`.
- `apple-app-site-association` (iOS): App ID `44YB79XJL7.app.frecu.movil`
  con las rutas `/j/*` y `/??????`.

Solo surten efecto con el Worker desplegado. Después de desplegar, Android
verifica el dominio al instalar la app; para repetirlo en un teléfono ya
instalado:

```bash
adb shell pm verify-app-links --re-verify app.frecu.movil
adb shell pm get-app-links app.frecu.movil
```

iOS lee el archivo a través de la CDN de Apple, que puede tardar en
actualizarse.
