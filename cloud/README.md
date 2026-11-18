# Frecu en internet (Cloudflare)

Punto de encuentro para el modo internet de Frecu. Es un Worker de Cloudflare
con un Durable Object por sala que hace de **relé en estrella** entre el
anfitrión y sus invitados. El anfitrión sigue siendo la autoridad de la frecu
(valida el código, asigna ids, enruta); aquí no se guarda nada más que el
SHA-256 del secreto del anfitrión. No hay servidor propio que mantener.

## Contrato

| Ruta | Qué hace |
| --- | --- |
| `GET /rooms/<id>/host?secret=<s>&term=<n>` (WebSocket) | El primero que llega reclama la sala. Secreto distinto → `403`. El mismo secreto con un turno igual o mayor reemplaza la conexión anterior (`4000`) y cierra a sus invitados (`1012`); con un turno menor que el vigente → `409`. `term` es opcional (entero ≥ 1; sin él cuenta como 0; mal formado → `400`). |
| `GET /rooms/<id>/guest` (WebSocket) | Sin anfitrión conectado → `404`. Máximo 16 invitados con `join` a la vez y 16 sockets sin `join` (`503`). El socket no ocupa plaza ni se anuncia al anfitrión (`open`) hasta su primer mensaje, que debe ser un `join` (si no, `1008`; si ya no hay plaza, `1013`); sin `join` en 10 s se cierra (`1008`). Responde solo `{"type":"beat"}` con `{"type":"beat_ack"}`, sin despertar a la sala. |
| `POST /rooms/<id>/turn` | Credenciales TURN de Cloudflare Realtime como `{"iceServers":[…]}`, más `stun:stun.cloudflare.com:3478`, que vencen en `TURN_TTL_SECONDS` (4 h; ver [TURN solo para miembros](#turn-solo-para-miembros)). Solo para quien está en la frecu: la IP (`CF-Connecting-IP`) debe ser de la red de un WebSocket abierto en la sala (anfitrión vigente o invitado conectado): la misma IPv4, o el mismo prefijo /64 en IPv6; si no → `403`. Más de 10 peticiones por minuto desde la misma IP → `429`. Sin anfitrión → `404`. |
| `GET /.well-known/assetlinks.json` y `GET /.well-known/apple-app-site-association` | Asocian el dominio a la app (App Links de Android y Universal Links de iOS para `/j/*` y `/??????`): JSON (`application/json`) sin redirección, con `Cache-Control: public, max-age=3600`. Otro archivo → `404`; un método que no sea `GET` ni `HEAD` → `405`. Ver [Abrir la app desde el enlace](#abrir-la-app-desde-el-enlace). |
| `GET /a/<alias>` | Datos públicos de la frecu que tiene el alias: `{"room":"<id>","name":…,"n":…}` (`name` y `n` solo si el anfitrión mandó `room_info`), con `Cache-Control: no-store` y nunca el código. Alias libre → `404`; mal formado → `400`. No importan las mayúsculas. |
| `GET /<alias>` | Enlace corto (`join.frecu.app/7KQ2X9#4827`): la página del invitado, con su CSP, el `<title>` y las metas Open Graph de la vista previa (`og:title` «<nombre> · <nota>», como «Ruta del domingo · Mi₅»; `og:description` fija; `og:image` `https://frecu.app/og.png` seguida de `og:image:type` `image/png`, `og:image:width` `1200` y `og:image:height` `630`; `twitter:card` `summary_large_image`), escapados y sin caché. Si el alias está libre, se sirve igual con el título «Frecu». Las rutas fijas (`j`, `a`, `rooms`) se evalúan antes. |
| `GET /j/<id>` | Página del invitado web (`build/public/invitado.html`) con su CSP y `Cache-Control: public, max-age=300`. Lleva la misma vista previa que el enlace corto con el título fijo «Frecu» (el servidor no ve ni el nombre ni el código, que van en el fragmento), sin el id de sala. Lee `#c=…&n=…&name=…` en el navegador, muestra la invitación (nombre recordado, «Entrar a la frecu») y ofrece «¿Tienes Frecu? Abrir en la app» hacia `frecu://join?x=<id>&c=…`. |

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

- Al anfitrión: `{"t":"open","c":"…","k":"…"}` (nuevo invitado; `k` son los
  primeros 16 hex del SHA-256 de su IP), `{"t":"msg","c":"…","d":"…"}` (texto
  del invitado tal cual) y `{"t":"close","c":"…"}` (el invitado se fue).
- Al anfitrión, al conectar: `{"t":"alias","alias":"7KQ2X9"}` (el alias de su
  frecu; si no se pudo reservar, no llega).
- Del anfitrión: `{"t":"msg","c":"…","d":"…"}` (se entrega `d` tal cual a ese
  invitado), `{"t":"close","c":"…"}` (se cierra a ese invitado) y
  `{"t":"room_info","name":"…","n":16}` (datos públicos para `/a/<alias>` y la
  vista previa; no se reenvía: el nombre se recorta a 60 caracteres y `n` vale
  de 0 a 23, lo demás se descarta). Los mensajes de contrato están en
  `test/fixtures/protocolo/alias.json` y `room_info.json`.

Los invitados nunca se hablan entre sí. Si el anfitrión se desconecta sin
turno (app anterior), se cierra a todos los invitados (código `1001`). Si se
conectó con turno, la frecu admite traspaso: los invitados siguen abiertos
durante la gracia (10 s) y reciben `{"t":"host_lost"}`; el sucesor la toma
conectándose como anfitrión con el mismo secreto y un turno mayor, y los
invitados vuelven a entrar por su socket. Si nadie la toma en la gracia, se
cierra a los invitados (`1001`). Mensajes de más de 64 KB o
binarios cierran al invitado (`1009` / `1003`). Una sala sin anfitrión durante
24 h olvida su secreto.

El código de la frecu viaja en el fragmento de `/j/<id>#c=…` o de
`/<alias>#<código>`: el navegador no lo manda al servidor, así que no llega a
los registros del Worker.

## TURN solo para miembros

- **Pertenencia:** al aceptar cada WebSocket (anfitrión e invitado), el Durable
  Object guarda en su `Attachment` solo hashes cortos (16 hex de SHA-256), nunca
  la IP en claro: `k`, el de la IP exacta (el mismo del sobre `open`); `n`, el
  de su red; y `f`, su familia (4 o 6). La red (`src/ip.ts`) es la IPv4 exacta
  o, en IPv6, el prefijo /64, porque un teléfono rota sus direcciones temporales
  dentro de él; antes de cortarlo se normaliza la forma (`::`, mayúsculas,
  ceros a la izquierda, zona `%…`) y una IPv4 mapeada (`::ffff:a.b.c.d`) cuenta
  como IPv4. `POST /turn` solo pide credenciales a Cloudflare si la red de la
  petición es la de un socket abierto: el anfitrión vigente (también quien toma
  la frecu en un traspaso; el retirado ya no cuenta) o un invitado que no se
  fue. Un socket abierto antes de guardar `n` se compara por la IP exacta.
- **Registro del `403`:** cada uno deja un `console.warn` con la familia de la
  petición y si la sala tiene sockets de la otra familia, sin la IP (`TURN
  negado: … (petición IPv4; la sala tiene sockets IPv6: sí)`). Sirve para medir
  a los miembros que abren el socket por una familia y piden TURN por la otra
  (IPv4↔IPv6), que la regla no cubre; esos se quedan con el STUN de Cloudflare.
- **Vida corta:** `TURN_TTL_SECONDS` en `[vars]` de `wrangler.toml` (14400 =
  4 h; `src/turn.ts` la acota entre 60 s y 24 h y usa 4 h si no vale).
- **Límite por IP:** binding de Rate Limiting `TURN_LIMITER` (`[[ratelimits]]`,
  10 por 60 s, clave = IP). Se comprueba antes de despertar a la sala; pasado el
  límite responde `429` con `Retry-After: 60`.
- **Quién pide y cuándo:** la app instalada pide tras el `welcome` (socket ya
  abierto) y no cambia. El invitado web también pide al recibir el `welcome`
  (`LazyIceServers` en `guest/mesh.ts`) y repite una vez a 1 s si recibe `403`.

### Corte de compatibilidad

Al desplegar esta versión:

- Un anfitrión conectado desde antes (su socket hibernado no guardó el hash)
  recibe `403` en `/turn` hasta que reconecte su relé; un invitado conectado
  desde antes, igual hasta volver a entrar. Ambos siguen con el STUN de
  Cloudflare, como cuando TURN no responde.
- Un invitado web con la página anterior en caché (hasta 5 min) pide TURN en
  paralelo al abrir el socket: si la petición llega antes que el socket recibe
  `403` y se queda con STUN. Al recargar usa la página nueva.
- Las credenciales que ya se entregaron siguen valiendo sus 24 h; las nuevas
  vencen en 4 h. Una frecu de más de 4 h por TURN puede necesitar reconectar
  (pendiente: renovarlas al reconectar).

## Página del invitado web

Quien abre el enlace de una frecu por internet entra desde el navegador
(prototipo `docs/diseno/prototipo/invitado-web.html`). Es TypeScript sin
framework de UI:

- `guest/`: el código (`invitado.ts`, `invite.ts`, `i18n.ts`), su HTML, su CSS
  y `_headers` (CSP y caché de los assets).
- `npm run build` arma `build/public/` (no se versiona): copia lo de `guest/`,
  copia de `../web/public/` el motor del prototipo (`vendor/`), las fuentes
  (`fonts/`, con su licencia OFL), `fuentes.css` y `favicon.svg`, y empaqueta
  `guest/invitado.ts` con esbuild (el que trae wrangler). `wrangler dev` y
  `wrangler deploy` lo corren solos (`[build]` en `wrangler.toml`).
- `wrangler.toml` sirve `build/public/` como assets; `/rooms/*` y `/j/*` pasan
  siempre por el Worker, que valida el id y responde `invitado.html` con
  `script-src 'self'` (sin scripts en línea) y nada de terceros.
- Por el enlace corto (`/<alias>#4827` o `#c=4827`, el alias sin importar
  mayúsculas), la página pide `/a/<alias>` y entra con el `room` real, el
  nombre y la nota que da el Worker; con `404` muestra «Esta frecu no está al
  aire». Su «Compartir enlace» comparte solo la URL (`navigator.share({url})`,
  o la copia sin hoja del sistema), sin texto alrededor, para que el chat arme
  la vista previa: por alias, `https://join.frecu.app/<alias>#<código>`; por
  `/j/<id>`, el enlace largo de la página.

- `relay=1` (**solo para pruebas de consumo**): obliga a que todos los
  enlaces WebRTC del invitado (voz y audio compartido) usen solo candidatos del
  relé TURN (`iceTransportPolicy: 'relay'`), para medir el peor caso de datos.
  Va en el fragmento o en la consulta: `/<alias>#4827&relay=1` (el fragmento del
  alias es el código; también `?relay=1`), `/j/<id>#c=4827&relay=1`. Deja una
  línea en la consola y una etiqueta «relay» discreta abajo a la izquierda. Un
  enlace compartido normal nunca la lleva; sin ella, nada cambia. Solo sirve en
  frecus por internet (las locales no dan TURN). La app tiene su equivalente
  con `--dart-define=FRECU_FORCE_RELAY=true`.

- `diag=1` (**solo para pruebas reales**): registro de diagnóstico en el
  propio navegador (`guest/diag.ts`). Va en la consulta, antes del fragmento:
  `https://join.frecu.app/<alias>?diag=1#4827` o `/j/<id>?diag=1#c=…`. Queda
  activo en ese navegador para las próximas cargas (marca `frecu.diag` en
  `localStorage`); también se activa con `localStorage.setItem('frecu.diag','1')`
  y se apaga con `frecuDiag.off()`. Apagado no cambia nada ni escribe nada.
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

   El Worker se sirve en `https://join.frecu.app`: `routes` en `wrangler.toml`
   lo declara como dominio personalizado (`custom_domain = true`) y Cloudflare
   crea el DNS y el certificado al publicar, si la zona `frecu.app` está en la
   misma cuenta. Sigue también en `https://frecu-cloud.<tu-subdominio>.workers.dev`
   (la URL que imprime Wrangler) para las versiones de la app compiladas con ella:
   `workers_dev = true` en `wrangler.toml` la mantiene, porque sin esa línea
   Wrangler 4 la desactiva al publicar con `routes`.
   `preview_urls = false` desactiva las Preview URLs (direcciones públicas por
   versión en workers.dev), que Frecu no usa.
   El Durable Object usa SQLite, que está incluido en el plan gratis.

## Pasar la URL a la app

La app toma la URL al compilar; sin ella el modo internet queda apagado y solo
funciona la red local:

```bash
flutter run --dart-define=FRECU_CLOUD_URL=https://join.frecu.app
```

Lo mismo para `flutter build apk` / `flutter build ipa`. Las versiones ya
compiladas con la URL de workers.dev siguen funcionando: es el mismo Worker.

## Abrir la app desde el enlace

`src/app_links.ts` publica los dos archivos de `/.well-known/` con los que
tocar `join.frecu.app/j/<id>#…` o `join.frecu.app/<alias>#…` abre Frecu, si
está instalada, en vez del navegador:

- `assetlinks.json` (Android): paquete `com.frecu.frecu` y las huellas SHA-256
  de `ANDROID_CERT_SHA256`. **Hoy solo lleva la huella de la clave de
  depuración** del Mac de desarrollo, que firma todas las compilaciones. Antes
  de publicar en Play hay que agregar la de Play App Signing (*Play Console →
  Integridad de la app → Firma de apps*) y la de la clave de subida si se
  reparten compilaciones fuera de Play, y quitar la de depuración.
- `apple-app-site-association` (iOS): App ID `6C8T355C66.com.frecu.frecu`
  con las rutas `/j/*` y `/??????`.

Solo surten efecto con el Worker desplegado. Después de desplegar, Android
verifica el dominio al instalar la app; para repetirlo en un teléfono ya
instalado:

```bash
adb shell pm verify-app-links --re-verify com.frecu.frecu
adb shell pm get-app-links com.frecu.frecu
```

iOS lee el archivo a través de la CDN de Apple, que puede tardar en
actualizarse.
