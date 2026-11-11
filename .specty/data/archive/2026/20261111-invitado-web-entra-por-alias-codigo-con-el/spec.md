---
kind: standard
epic: 20261111-enlace-corto-de-la-frecu-por-internet
slice: C3
---

# Invitado web: entra por `/<alias>#<código>` con el nombre y la nota del Worker, y comparte el enlace corto

## Objetivo

Quien abre `join.frecu.app/7KQ2X9#4827` en el navegador entra a la frecu igual que con el enlace largo: la página resuelve el alias con `GET /a/<alias>`, muestra el nombre y la nota que da el Worker y entra con el código del fragmento. Si entró por el enlace corto, «Compartir enlace» comparte ese mismo enlace corto con el texto de la app.

## Fuera de alcance

- El Worker: `GET /a/<alias>` y `GET /<alias>` ya existen (C1).
- La app (C2) y la landing (C4).
- Cambiar el enlace largo `/j/<id>#c=…`: se lee y se comparte como hoy.
- Pantallas nuevas: se usan la invitación, el aviso de enlace sin código y «Esta frecu no está al aire» que ya existen.

## Supuestos

- A1: El código del enlace corto va en el fragmento como `#4827` (lo que comparte la app) o como `#c=4827`; el navegador nunca lo manda al servidor.
- A2: Un alias libre, o un `/a/<alias>` que no responde, se muestra como «Esta frecu no está al aire»; su «Intentar de nuevo» vuelve a resolver el alias.
- A3: El texto de «Compartir enlace» por alias es el de la app (`shareText` en es y en) con el enlace sin `https://`, y el host es el de la página (`join.frecu.app` en producción). Si aún no se conoce el nombre de la frecu, comparte solo el enlace corto.
  - impacto: bajo
- A4: La CSP de la página (`connect-src 'self'`) ya permite pedir `/a/<alias>` al mismo origen.

## Criterios de aceptación

- AC6: CUANDO el invitado abre `/<alias>#<código>` (alias de 6 caracteres de `23456789ABCDEFGHJKMNPQRSTUVWXYZ`, sin importar mayúsculas; código como `#4827` o `#c=4827`) ENTONCES la página pide `/a/<alias>`, muestra el nombre y la nota que da el Worker y entra con el `room` real y el código como con el enlace largo. Si `/a/<alias>` da 404, muestra «Esta frecu no está al aire»; sin código, el aviso de enlace sin código. «Compartir enlace» comparte «Únete a mi frecu «<nombre>» en Frecu: join.frecu.app/<alias>#<código>» si entró por alias, y el enlace largo como hoy si entró por `/j/<id>#c=…`, que sigue funcionando igual.

## Diseño

- **`cloud/guest/invite.ts`:**
  - `parseInvite(pathname, hash)` reconoce además `/<alias>` (mayúsculas o minúsculas, barra final opcional) y devuelve `{ alias, code }` (`ShortInvite`). El código sale de `c=` o del fragmento entero si son solo dígitos. Sin código, `missingCode`.
  - `resolveAlias(short, fetch)`: pide `/a/<ALIAS>` sin caché. Con 200 y un `room` de 32 hex devuelve la `Invite` con `id = room`, `alias`, `roomName = name` y `note = n` (validados como hoy). Con 404, otro estado, JSON inválido o error de red, `{ error: "offAir" }`.
  - `Invite` gana `alias?`. `shareContent(invite, roomName, t, origin)` devuelve `{ text }` con `t.shareText(nombre, "<host>/<alias>#<código>")` si hay alias y nombre, `{ url: "<origin>/<alias>#<código>" }` si hay alias sin nombre, y `{ url }` de la página si no hay alias.
  - `shareLink(data, deps)` comparte ese contenido con la hoja del sistema o copia el texto o el enlace.
- **`cloud/guest/i18n.ts`:** `shareText(name, link)` en es («Únete a mi frecu «$name» en Frecu: $link») y en («Join my frecu “$name” on Frecu: $link»), como `room.sheets.invite.internet.shareText` de la app.
- **`cloud/guest/invitado.ts`:** `showInvite` resuelve el alias antes de pintar (descarta la respuesta si otra navegación la adelantó). `offAir` pinta la pantalla de fuera del aire y su «Intentar de nuevo» vuelve a `showInvite`.
- **`cloud/guest/call.ts`:** «Compartir enlace» usa `shareContent` con el nombre de la frecu de la sesión.

## Archivos

- modificar cloud/guest/invite.ts — leer `/<alias>` y el código corto, resolver el alias con `/a/<alias>` y armar lo que se comparte
- modificar cloud/guest/i18n.ts — texto `shareText` en es y en, como la app
- modificar cloud/guest/invitado.ts — resolver el alias antes de pintar y mostrar fuera del aire si no existe
- modificar cloud/guest/call.ts — «Compartir enlace» comparte el enlace corto si entró por alias
- crear cloud/test/guest-alias.test.ts — pruebas de AC6
- modificar cloud/README.md — la página del invitado también lee `/<alias>#<código>`

## Tareas

- [x] T1: Leer `/<alias>#<código>`, resolverlo con `/a/<alias>` y armar lo que se comparte
  - files: cloud/guest/invite.ts, cloud/guest/i18n.ts, cloud/test/guest-alias.test.ts
  - ac: AC6
  - verify: cd cloud && npm run typecheck && npm test
- [x] T2: La página entra por alias, muestra fuera del aire si no existe y comparte el enlace corto
  - files: cloud/guest/invitado.ts, cloud/guest/call.ts, cloud/README.md
  - ac: AC6
  - verify: cd cloud && npm run typecheck && npm test && npx wrangler deploy --dry-run

## Riesgos

- R1: La épica «Invitado web» tiene pendiente su C7 (pruebas en teléfonos) sobre `cloud/guest/` — este cambio no toca su worktree; el flujo de `/j/<id>` queda igual y sus pruebas siguen pasando.

## Cierre

### Resumen

La página del invitado lee el enlace corto `/<alias>#<código>` (también `#c=`, el alias sin importar mayúsculas), pide `/a/<alias>` sin el código y entra con el `room` real, el nombre y la nota del Worker. Con 404 muestra «Esta frecu no está al aire» y su «Intentar de nuevo» resuelve otra vez; sin código, el aviso de hoy. Por alias, «Compartir enlace» comparte «Únete a mi frecu «<nombre>» en Frecu: join.frecu.app/<alias>#<código>»; por `/j/<id>`, el enlace largo como hoy. Verificado con `npm run typecheck`, `npm test`, `npx wrangler deploy --dry-run`, y en `wrangler dev` (puerto 8811) con Chrome sin interfaz: un alias inexistente muestra fuera del aire sin excepciones ni avisos de CSP, y el alias de un anfitrión simulado muestra «Ruta del domingo».

### Desviaciones

- El enlace corto se lee con una función nueva, `parseLink`, que delega en `parseInvite` para el largo, en vez de ampliar `parseInvite`: así su tipo de retorno no cambia para el resto del código.

### Decisiones

- Cualquier respuesta de `/a/<alias>` que no sea 200 con un `room` de 32 hex (incluido un error de red) se muestra como fuera del aire.
- El código del enlace corto se acepta como `#<dígitos>` o `#c=<código>`.
- El host del texto compartido es el de la página (`join.frecu.app` en producción). Sin nombre de la frecu todavía, se comparte solo `https://<host>/<alias>#<código>`. Sin hoja del sistema se copia el mismo texto.
- `showAliasOffAir` pinta con `innerHTML` la vista `offAirView`, que solo lleva textos de i18n, sin datos del enlace ni del Worker (aviso CWE-79 de `specty check`).
- Una respuesta atrasada de `/a/<alias>` no pinta encima de otra navegación ni de una llamada en curso.

### Pendientes

- El navegador anota en la consola el 404 de `/a/<alias>` («Failed to load resource») cuando el alias no existe; no es un error de la página.
- Probar el enlace corto en teléfonos reales junto con el C7 de la épica «Invitado web».
- C2 (app) y C4 (landing) de la épica; desplegar el Worker lo decide el usuario.
