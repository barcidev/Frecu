---
kind: quick
---

# Detector de voz en microfono abierto del invitado web

## Objetivo

En modo micrófono abierto (`open`), el invitado web pasa a medir la actividad y el nivel real de su micrófono con Web Audio (`AnalyserNode`) usando los mismos umbrales y retención de la app (−36 dBFS, 400 ms de hold). Con ello emite `talk_state` (`isSpeaking: true/false`) al resto de la sala y anima `ptt.level` y su nodo propio en la malla con el nivel real en lugar de la onda sintética fija.

## Archivos

- modificar cloud/guest/talk.ts — detector de actividad vocal, lectura periódica de nivel con AnalyserNode, emisión de talk_state y limpieza al silenciar, cambiar pista o cerrar
- modificar cloud/guest/call.ts — conectar el stream y AudioContext al detector de Talk, actualizar el nivel en la pantalla y limpiar al cambiar pista o terminar la llamada
- modificar cloud/guest/ui/room.ts — pasar el nivel real del micrófono a ptt.level y al nodo propio de la malla cuando habla en modo abierto
- crear cloud/test/talk.test.ts — pruebas de umbral/hold, muestreo con AnalyserNode, talk_state, limpieza y estado de UI (ptt.level y nodo propio)

## Tareas

- [x] T1: Implementar detección y nivel real de voz en micrófono abierto del invitado web y sus pruebas
  - files: cloud/guest/talk.ts, cloud/guest/call.ts, cloud/guest/ui/room.ts, cloud/test/talk.test.ts
  - verify: cd cloud && npm run typecheck && npm test

## Cierre

### Resumen

Detector de voz (-36 dBFS, 400 ms hold) y medidor VU con AnalyserNode en micrófono abierto, emisión de talk_state y nivel real en ptt.level y nodo propio
