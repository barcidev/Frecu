---
kind: standard
epic: 20261111-enlace-corto-de-la-frecu-por-internet
slice: C4
---

# Landing: /unirse y el escáner aceptan el enlace corto y el alias suelto

## Objetivo

La página /unirse de frecu.app y su escáner QR aceptan el enlace corto de la frecu (`join.frecu.app/7KQ2X9#4827`) y el alias suelto (`7KQ2X9#4827`), además de los formatos de hoy, y llevan al invitado web en `https://join.frecu.app/<ALIAS>#<código>`.

## Fuera de alcance

- El Worker, la app y el invitado web (`cloud/`, `lib/`): son los cortes C1, C2 y C3.
- Resolver el alias o mostrar el nombre y la nota de la frecu en la tarjeta del escáner: la landing no consulta al Worker; con el enlace corto la tarjeta dice que no tiene nombre.
- Desplegar la landing.

## Supuestos

- A1: El alias son 6 caracteres de `23456789ABCDEFGHJKMNPQRSTUVWXYZ` y el código son dígitos, como en la épica.
- A2: Un alias sin código (`7KQ2X9` o `join.frecu.app/7KQ2X9`) es una invitación incompleta: da «Al enlace le falta el código de la frecu.».

## Criterios de aceptación

- AC7: CUANDO alguien pega o escanea en /unirse `join.frecu.app/<alias>#<código>` (con o sin `https://`, de cualquier host, en mayúsculas o minúsculas, con `#<código>` o `#c=<código>`) o solo `<alias>#<código>` ENTONCES la página lleva a `https://join.frecu.app/<ALIAS>#<código>` con el alias en mayúsculas. Sin código, muestra «Al enlace le falta el código de la frecu.». `/j/<id>#c=…` y `frecu://join?…` siguen como hoy, y `/unirse` u otras rutas que no son un alias no son una invitación.

## Diseño

- `leerInvitacion` prueba primero el alias suelto (`^<alias>(#…)?$`) y, en los enlaces https, la ruta `/<alias>/?` después de `/j/<id>`. El código sale del fragmento si son solo dígitos, o de su `c`.
- El placeholder del campo de `unirse.html` pasa a `join.frecu.app/7KQ2X9#4827`.

## Archivos

- modificar web/public/unirse.js — `leerInvitacion` acepta el enlace corto y el alias suelto
- modificar web/public/unirse.html — placeholder con el enlace corto
- modificar web/test/unirse.test.mjs — pruebas AC7

## Tareas

- [x] T1: /unirse y el escáner aceptan el enlace corto y el alias suelto
  - files: web/public/unirse.js, web/public/unirse.html, web/test/unirse.test.mjs
  - ac: AC7
  - verify: bash web/verificar.sh --deploy

## Cierre

### Resumen

`leerInvitacion` (`web/public/unirse.js`), que usan /unirse y el escáner, acepta el enlace corto `join.frecu.app/<alias>#<código>` (cualquier host, con o sin `https://`, con `/` final) y el alias suelto `<alias>#<código>`, en mayúsculas o minúsculas, con `#4827` o `#c=4827`, y lleva a `https://join.frecu.app/<ALIAS>#<código>`. Sin código da «Al enlace le falta el código de la frecu.». El placeholder del campo pasa a `join.frecu.app/7KQ2X9#4827`. Siete pruebas `AC7` nuevas; las de antes pasan sin cambios y `bash web/verificar.sh --deploy` sale en verde.

### Desviaciones

- Ninguna.

### Decisiones

- El alias sin `#` (`7KQ2X9`) cuenta como invitación sin código, no como «no es una invitación».
- El código del enlace corto debe ser solo dígitos; del fragmento solo viaja el código (no `n` ni `name`).
- El texto de ayuda de `unirse.html` no menciona el formato, así que no cambió.

### Pendientes

- Ninguno de este corte; probar en el navegador /unirse con un alias real cuando estén desplegados C1 y C3.
