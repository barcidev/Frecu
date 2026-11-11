---
kind: epic
---

# Enlace corto de la frecu por internet

## Objetivo

El enlace que se comparte de una frecu por internet pasa de `https://join.frecu.app/j/<32 hex>#c=…&n=…&name=…` a `join.frecu.app/7KQ2X9#4827`. Así se lee, se dicta y se ve bien en un chat, con una vista previa que muestra el nombre y la nota de la frecu. El prototipo aprobado es `docs/diseno/prototipo/enlace-corto.html`.

## Fuera de alcance

- Cambiar el QR de la app (`frecu://join?…`): sigue igual, porque lleva la red local.
- Enlaces universales o App Links para que `join.frecu.app` abra la app instalada.
- Alias elegidos por el anfitrión o alias permanentes que sobrevivan al cierre de la frecu.
- Una imagen de vista previa distinta por frecu: la imagen es la de la marca y lo propio de cada frecu va en el título y la descripción.
- Desplegar el Worker, la landing o la app: lo decide el usuario.
- El registro de usuarios y la función Pro.

## Supuestos

- A1: El código de acceso de 4 dígitos sigue protegiendo la entrada, y el Durable Object ya frena a quien prueba códigos. Por eso un alias de 6 caracteres (31⁶ ≈ 887 millones) no baja la seguridad frente al id de 128 bits: el id largo sigue siendo el de la sala.
  - impacto: alto
- A2: El nombre y la nota de la frecu se pueden mostrar a quien tenga el alias sin el código, porque son los mismos datos que hoy viajan en el enlace (`name` y `n`).
- A3: Un Durable Object por alias (SQLite, plan gratis) basta para reservarlo de forma única y liberarlo, sin KV.
- A4: Los enlaces largos `/j/<id>#c=…` deben seguir funcionando para las versiones de la app ya instaladas y para los QR.

## Criterios de aceptación

- AC1: CUANDO el anfitrión conecta su WebSocket a una frecu por internet ENTONCES el Worker le reserva un alias único de 6 caracteres del alfabeto `23456789ABCDEFGHJKMNPQRSTUVWXYZ` (sin 0, O, 1, I ni L) y se lo envía en un mensaje aditivo. Si el anfitrión se reconecta o hay traspaso con el mismo id de sala, el alias es el mismo.
- AC2: CUANDO la frecu se cierra (el anfitrión sale y vence la gracia) ENTONCES el alias se libera, y `join.frecu.app/<alias>` muestra «Esta frecu no está al aire».
- AC3: CUANDO el anfitrión abre la frecu ENTONCES publica en el Worker el nombre y la nota de la frecu, y `GET /a/<alias>` responde JSON con el id de sala, el nombre y la nota, sin el código ni otros datos.
- AC4: CUANDO alguien pide `GET /<alias>` (también en minúsculas) ENTONCES el Worker sirve la página del invitado con `og:title` «<nombre> · <nota>» y `og:description` «Te invitaron a una frecu. Entra desde el navegador o con la app Frecu.», escapados, más `og:image` de la marca. Si el alias no existe, la página muestra fuera del aire.
- AC5: CUANDO la app comparte o muestra el enlace de una frecu por internet que ya tiene alias ENTONCES usa `https://join.frecu.app/<alias>#<código>`. El texto compartido es «Únete a mi frecu «<nombre>» en Frecu: join.frecu.app/<alias>#<código>» (y su versión en inglés). Sin alias todavía, la app usa el enlace largo de hoy.
- AC6: CUANDO el invitado abre `join.frecu.app/<alias>#<código>` en el navegador ENTONCES la página resuelve el alias con `/a/<alias>`, muestra el nombre y la nota que da el Worker y entra con el código del fragmento, igual que con el enlace largo. `/j/<id>#c=…` sigue funcionando como hoy.
- AC7: CUANDO alguien pega o escanea en la /unirse de la landing `join.frecu.app/<alias>#<código>`, o solo `<alias>#<código>` ENTONCES la página lleva a `https://join.frecu.app/<ALIAS>#<código>`. Los formatos de hoy (enlace largo y `frecu://join`) siguen sirviendo.

## Diseño

- **Worker (`cloud/src/`):**
  - Nueva clase de Durable Object `Alias` (SQLite) con `idFromName(alias)`. Su método `claim(roomId)` reserva el alias si está libre o ya es de esa sala; `release(roomId)` lo libera.
  - `Room` guarda su alias y los datos públicos (nombre y nota). Al conectar el anfitrión, si la sala no tiene alias, prueba alias al azar hasta reservar uno y se lo manda en el mensaje `alias` (`{"t":"alias","alias":"7KQ2X9"}`). El anfitrión publica sus datos con `room_info` (`{"t":"room_info","name":…,"n":…}`). Al cerrarse la sala, libera el alias.
  - Rutas nuevas: `GET /a/<alias>` (JSON) y `GET /<alias>`, que sirve `invitado.html` con las metas OG reescritas. Para eso se usa `HTMLRewriter` o una plantilla escapada.
  - Migración `v2` con `new_sqlite_classes = ["Alias"]` y su binding en `wrangler.toml`.
  - Fixtures de protocolo nuevos en `cloud/test/fixtures/protocolo/`, compartidos con Dart.
- **App (Dart):**
  - La sesión de internet del anfitrión recibe `alias` y lo guarda en el estado de la frecu, y manda `room_info` al abrir y cuando cambia el nombre.
  - `CloudConfig.shortInviteLink(alias, code)` y la hoja de invitar (`invite_sheet.dart`) usan el enlace corto cuando lo hay.
  - Los textos `shareText` en es y en: el enlace sin `https://` en el texto visible.
- **Invitado web (`cloud/guest/`):**
  - `invite.ts` reconoce la ruta `/<alias>`, pide `/a/<alias>` y llena el nombre y la nota desde la respuesta. Con el id real sigue el flujo de hoy.
  - «Compartir enlace» del invitado comparte el enlace corto.
- **Landing (`web/public/unirse.js`):** `leerInvitacion` acepta el enlace corto y el alias suelto, con sus pruebas en `web/test/unirse.test.mjs`. El escáner usa la misma función.

## Cortes

- C1: Worker: alias por frecu (Durable Object `Alias`, reserva, envío al anfitrión, liberación al cerrar), datos públicos con `room_info`, `/a/<alias>` y `/<alias>` con vista previa, más los fixtures de protocolo
  - ac: AC1, AC2, AC3, AC4
- C2: App: recibe el alias, publica `room_info` y comparte y muestra `join.frecu.app/<alias>#<código>`
  - ac: AC5
  - depends: C1
- C3: Invitado web: entra por `/<alias>#<código>` con el nombre y la nota del Worker, y comparte el enlace corto
  - ac: AC6
  - depends: C1
- C4: Landing: /unirse y el escáner aceptan el enlace corto y el alias suelto
  - ac: AC7

## Riesgos

- R1: La épica «Invitado web» tiene pendiente su corte C7 (pruebas en teléfonos reales) sobre el mismo `cloud/guest/`. C3 cambia `invite.ts`, así que conviene que C7 se haga después de esta épica o que se coordinen.
- R2: Un alias que choca con una ruta existente (`j`, `a`, `rooms`). No pasa: los alias tienen 6 caracteres y las rutas cortas son de 1 o 5 letras. Aun así, las rutas fijas se evalúan antes.
- R3: Las versiones viejas de la app no mandan `room_info` ni conocen `alias`. Sus frecus siguen con el enlace largo, y si alguien abre su alias, la página muestra la frecu sin nombre ni nota.

## Cierre

### Resumen

- Las frecus por internet comparten `join.frecu.app/<alias>#<código>`, con un alias de 6 caracteres sin letras confundibles, en lugar del enlace largo con id de 32 caracteres y parámetros.
- **C1, el Worker:**
  - Durable Object `Alias` con migración `v2`.
  - El alias se reserva al conectar el anfitrión, se mantiene al reconectar y en el traspaso, y se libera al cerrar.
  - `room_info` guarda el nombre y la nota.
  - `GET /a/<alias>` responde JSON, y `GET /<alias>` sirve la página del invitado con las metas OG escapadas («<nombre> · <nota>»).
- **C2, la app:** el anfitrión recibe el alias y publica `room_info`. La hoja de invitar muestra y comparte «Únete a mi frecu «<nombre>» en Frecu: join.frecu.app/<alias>#<código>».
- **C3, el invitado web:** entra por `/<alias>#<código>` con el nombre y la nota del Worker, muestra «fuera del aire» si el alias no existe y comparte el enlace corto.
- **C4, la landing:** /unirse y el escáner aceptan el enlace corto y el alias suelto.
- Verificado en develop:
  - `web/verificar.sh --deploy`;
  - en `cloud/`, typecheck, 225 pruebas de vitest y dry-run;
  - las 1431 pruebas de `flutter test`.

### Desviaciones

- C3 lee el enlace corto con una función nueva, `parseLink`. `parseInvite` sigue leyendo solo el enlace largo.
- No hubo que cambiar los textos `shareText` de la app: ya tenían la frase pedida.

### Decisiones

- El código va en el fragmento (`#4827`), que nunca llega al Worker.
- El QR de la app (`frecu://join`) no cambia.
- Los enlaces largos `/j/<id>#c=…` siguen funcionando, para las versiones viejas de la app y para los QR.

### Pendientes

- Desplegar el Worker de `cloud/`, que trae la migración `v2` y el dominio `join.frecu.app`, y la landing de `web/`. Lo decide el usuario.
- Probar en teléfonos reales con el Worker desplegado, junto con el C7 de la épica «Invitado web».
- Solo el anfitrión conoce el alias: si un invitado de la app invita a alguien, comparte el enlace largo.
