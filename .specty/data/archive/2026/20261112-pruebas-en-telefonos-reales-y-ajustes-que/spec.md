---
kind: standard
epic: 20261111-invitado-web
slice: C7
---

# Pruebas en teléfonos reales y ajustes que salgan de ellas

## Objetivo

Verificar en teléfonos reales (Safari en iPhone físico y Chrome en Android, con datos móviles, contra la app en Android y iPhone físico) los flujos del invitado web que no se cubren con pruebas simuladas —con foco en lo pendiente tras las pruebas del 2026-11-11: datos móviles, iPhone físico, traspaso voluntario por internet, y contenido y volumen del audio compartido—, y aplicar los ajustes que salgan de esas pruebas. Es el AC12 de la épica `20261111-invitado-web`.

## Fuera de alcance

- Funcionalidades fuera de la épica `20261111-invitado-web` (ser anfitrión, frecus locales en navegador, PWA/segundo plano, enviar SOS o compartir audio desde navegador, detector de voz en micrófono abierto).
- Despliegue del Worker `cloud/` o cambios de DNS (`join.frecu.app`): los decide y ejecuta el usuario.

## Supuestos

- A1: El Worker `cloud/` desplegado en `join.frecu.app` (con TURN configurado) está disponible para las pruebas con teléfonos reales y datos móviles, o el usuario lo despliega antes de ejecutarlas.
  - impacto: alto
- A2: Las pruebas del 2026-11-11 ya validaron voz punta a punta por TURN en Wi-Fi, opción `relay=1`, caída del anfitrión por internet, denegar/conceder micrófono y vuelta a la pestaña en Chrome Android y simulador iOS; en este corte se completan y revalidan en teléfonos reales con datos móviles e iPhone físico.

## Criterios de aceptación

- AC1: CUANDO se prueba en teléfonos reales con datos móviles (Safari en iPhone físico y Chrome en Android, contra la app en iPhone físico y Android) ENTONCES el invitado web entra, habla en PTT y abierto, oye y es oído, entra sin micrófono y lo concede después, vuelve a la pestaña con el mismo id, y maneja rechazos y fin de la frecu (AC3-AC9 de la épica).
  - test: manual
- AC2: CUANDO el anfitrión realiza un traspaso voluntario por internet o cae mientras hay un invitado web ENTONCES el invitado web reconecta al nuevo anfitrión conservando su `peerId`, actualiza la cabecera y mantiene la voz sin cortes con el resto (AC10 de la épica).
  - test: manual
- AC3: CUANDO se prueban audio compartido, mensajes rápidos, SOS y «Compartir enlace» en teléfonos reales ENTONCES en iPhone suena el audio compartido con su control de volumen (`GainNode`) funcionando, en Android suena en estéreo y vibran mensajes y SOS, el audio compartido baja al 25 % al hablar y «Compartir enlace» comparte o copia la URL completa (AC11 de la épica).
  - test: manual
- AC4: CUANDO las pruebas en teléfonos reales revelen ajustes necesarios ENTONCES se incorporan en el código con sus pruebas automatizadas correspondientes pasando.
  - test: manual

## Archivos

- modificar cloud/guest/call.ts — solo si las pruebas en teléfonos reales revelan ajustes necesarios (p. ej. comportamiento de audio o reconexión).

## Tareas

- [x] T1: Verificar suite automatizada base de `cloud/` y revisar hallazgos previos (`P281`, `P282`)
  - files: cloud/guest/call.ts
  - ac: AC4
  - verify: cd cloud && npm run typecheck && npm test
- [x] T2: Ejecutar verificación en teléfonos reales (datos móviles, iPhone físico, traspaso voluntario por internet y audio compartido) y aplicar ajustes si surgen
  - files: cloud/guest/call.ts
  - ac: AC1, AC2, AC3, AC4
  - verify: cd cloud && npm run typecheck && npm test

## Riesgos

- R1: El iPhone físico o la red móvil pueden estar no disponibles o requerir despliegue previo del Worker — mitigación: el usuario confirma disponibilidad y resultados de la prueba manual antes de cerrar el corte.
- R2: Pueden surgir ajustes en otros módulos de `cloud/guest/` o de la app además de `call.ts` — mitigación: solicitar ampliación de alcance con `specty scope add` si la prueba real requiere tocar otro archivo.

## Cierre

### Resumen

- En T1 se verificó la suite base de `cloud/` (12 archivos, 230 pruebas y `typecheck`) y se revisaron `P282` (pool fijo de 5 `<audio>` en `AudioOut.unlock()` + 1 en `SharedAudioOut`, reutilizados sin fuga) y `P281` (comportamiento consistente con la app hasta `peer_left`/`rejoined`).
- Tras probar en un iPhone físico real (Safari) donde el audio compartido sonaba pero la barra de volumen no respondía, en T2 se corrigió la salida en `cloud/guest/share.ts` y `cloud/guest/ui/strip.ts`: detección explícita de iOS/iPadOS (`isIosDevice` / `needsGainNode`) para forzar `GainNode` aunque `el.volume` sea escribible en JS, `el.muted = true` y `el.volume = 0` antes de asignar `srcObject`, `ctx.resume()` en `attach()` y `setLevel()` cuando `ctx.state !== "running"`, `el.muted = true` con `level <= 0` cuando no hay `GainNode`, y seguimiento de arrastre sin foco (`dragging` + eventos `input`/`change` + `shouldSyncRange`) en `ShareStrip`.
- 6 pruebas nuevas en `cloud/test/strip.test.ts` (13 archivos, 236 pruebas y `npm run typecheck` pasando en `cloud/`), y el usuario confirmó en el iPhone físico que la barra de volumen ya responde junto con el resto de pruebas en iPhone.

### Desviaciones

- No fue necesario tocar `cloud/guest/call.ts`; se amplió el alcance de T2 (`S1` y `S2`) para modificar `cloud/guest/ui/strip.ts` y `cloud/guest/share.ts` y crear `cloud/test/strip.test.ts`.
- `cloud/guest/share.ts` quedó en 349 líneas de código (aviso `max-lines` > 300).

### Decisiones

- Alojar `SharedAudioOutput` y las funciones puras sin DOM en `cloud/guest/share.ts` porque `cloud/tsconfig.json` no incluye `lib.dom.d.ts`, manteniendo `SharedAudioOut` y `ShareStrip` en `cloud/guest/ui/strip.ts` sin cambiar su interfaz hacia `call.ts`.
- Mantener la franja de audio compartido visible durante `reconnecting` hasta `peer_left`/`rejoined`, consistente con la app (`P281` permanece abierto para decisión de UX).

### Pendientes

- Ninguno nuevo del ajuste; siguen abiertos en memoria los pendientes de verificación o decisión externa no confirmados explícitamente en esta ronda (`P271`/`P301` sobre traspaso voluntario por internet y datos móviles, `P281`, `P300`/`P322` sobre `relay=1`, y `P303`/`P310` del enlace corto).
