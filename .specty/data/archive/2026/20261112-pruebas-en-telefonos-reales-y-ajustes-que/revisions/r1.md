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

- [ ] T1: Verificar suite automatizada base de `cloud/` y revisar hallazgos previos (`P281`, `P282`)
  - files: cloud/guest/call.ts
  - ac: AC4
  - verify: cd cloud && npm run typecheck && npm test
- [ ] T2: Ejecutar verificación en teléfonos reales (datos móviles, iPhone físico, traspaso voluntario por internet y audio compartido) y aplicar ajustes si surgen
  - files: cloud/guest/call.ts
  - ac: AC1, AC2, AC3, AC4
  - verify: cd cloud && npm run typecheck && npm test

## Riesgos

- R1: El iPhone físico o la red móvil pueden estar no disponibles o requerir despliegue previo del Worker — mitigación: el usuario confirma disponibilidad y resultados de la prueba manual antes de cerrar el corte.
- R2: Pueden surgir ajustes en otros módulos de `cloud/guest/` o de la app además de `call.ts` — mitigación: solicitar ampliación de alcance con `specty scope add` si la prueba real requiere tocar otro archivo.
