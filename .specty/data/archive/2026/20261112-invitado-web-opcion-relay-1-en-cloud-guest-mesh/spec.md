---
kind: standard
epic: 20261112-opcion-forzar-turn-para-pruebas-de-consumo
slice: C3
---

# Invitado web: opción relay=1 en cloud/guest/mesh.ts y call.ts (voz y audio compartido) con log, etiqueta y pruebas vitest, y la opción descrita en cloud/README.md

## Objetivo

El invitado web acepta `relay=1` (en el fragmento o en la consulta) y entonces crea todos sus `RTCPeerConnection` (voz y audio compartido) con `iceTransportPolicy: 'relay'`, para medir el peor caso de consumo de datos. Solo para pruebas; un enlace normal nunca la activa.

## Fuera de alcance

- Código Dart, Kotlin y Swift (cortes C1 y C2).
- Desplegar el Worker.
- Texto traducido: la etiqueta es técnica («relay»), solo visible con la opción.

## Supuestos

- A1: Solo las frecus por internet dan credenciales TURN; sin ellas, forzar relé deja sin candidatos.
  - impacto: alto
- A2: El fragmento del enlace corto es solo dígitos, así que la opción se combina como `#4827&relay=1` (o `?relay=1` en la consulta); en el enlace largo, `#c=…&relay=1`.

## Criterios de aceptación

- AC4: CUANDO el invitado web se abre con `relay=1` en el fragmento o la consulta ENTONCES crea sus `RTCPeerConnection` (voz y audio compartido) con `iceTransportPolicy: 'relay'`, deja una línea en el log y muestra una etiqueta discreta; sin el parámetro (o con otro valor), la configuración es idéntica a la de hoy.
- AC5: CUANDO se documenta ENTONCES cloud/README.md describe la opción como «solo para pruebas de consumo», con su forma en cada enlace.
  - test: manual
- AC6: CUANDO el enlace corto `/<alias>#<código>&relay=1` o el largo `/j/<id>#c=…&relay=1` se abre ENTONCES se leen igual que sin la opción.

## Diseño

- `relayRequested(hash, search)` y `withRelay(config, on)` en `cloud/guest/mesh.ts`; `parseLink` toma el código del primer tramo de dígitos antes de `&`.
- `call.ts` calcula `relay` una vez con `location` y lo aplica en los dos `createPeer`; escribe un `console.info`, y añade una etiqueta fija discreta.

## Archivos

- modificar cloud/guest/mesh.ts — `relayRequested` y `withRelay`.
- modificar cloud/guest/invite.ts — el enlace corto admite `&relay=1` tras el código.
- modificar cloud/guest/call.ts — usa la opción en los pares, log y etiqueta.
- modificar cloud/guest/invitado.css — estilo de la etiqueta.
- crear cloud/test/relay.test.ts — pruebas.
- modificar cloud/README.md — documenta la opción.

## Tareas

- [x] T1: relayRequested, withRelay, parseLink, call.ts y etiqueta
  - files: cloud/guest/mesh.ts, cloud/guest/invite.ts, cloud/guest/call.ts, cloud/guest/invitado.css
  - ac: AC4, AC6
  - verify: cd cloud && npm run typecheck
- [x] T2: pruebas vitest y README
  - files: cloud/test/relay.test.ts, cloud/README.md
  - ac: AC4, AC5, AC6
  - verify: cd cloud && npm test

## Riesgos

- R1: El invitado nuevo solo existe en dispositivos reales cuando el usuario despliegue el Worker.

## Cierre

### Resumen

El invitado web acepta `relay=1` (fragmento `#4827&relay=1` / `#c=…&relay=1`, o `?relay=1`): `call.ts` crea sus pares de voz y audio compartido con `iceTransportPolicy: 'relay'`, deja una línea en la consola y muestra la etiqueta «relay». `parseLink` admite `&relay=1` tras el código del alias. Pruebas en `cloud/test/relay.test.ts`; `npm test` pasa (230). Opción documentada en `cloud/README.md`.

### Desviaciones (respecto al plan)

- Ninguna de fondo; las tareas se partieron en código (T1) y pruebas con README (T2).

### Decisiones

- El fragmento del alias sigue siendo el código y la opción va tras `&`; `withRelay` devuelve la misma configuración cuando está apagada.
- La etiqueta no se traduce (es técnica) y es fija, sin tocar la sala.

### Pendientes

- Falta desplegar el invitado web (Worker) para usar la opción en dispositivos reales; lo decide el usuario.
- AC5 es de lectura manual del README.
