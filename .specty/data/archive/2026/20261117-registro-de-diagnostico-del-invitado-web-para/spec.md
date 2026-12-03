---
kind: standard
---

# Registro de diagnóstico del invitado web para pruebas reales

## Objetivo

Para las pruebas en la calle (en moto), el invitado web puede guardar un registro de diagnóstico en el propio navegador: estado de la señalización, latido, enlaces WebRTC con sus estadísticas y eventos. Se activa solo a pedido (`?diag=1` o `localStorage`) y se lee después desde la consola con `frecuDiag.dump()`. Apagado, no cambia nada para el usuario.

## Fuera de alcance

- Enviar el registro a un servidor o subirlo a ningún lado.
- Pantalla o botón visible para ver el registro.
- Cambios en el Worker (`cloud/src/`) o en la app Flutter (`lib/`).
- Desplegar el Worker.

## Supuestos

- A1: `localStorage` existe y acepta unos 2 MB por origen en Chrome y Safari móviles; si falla una escritura, se descarta lo más viejo y, si aun así falla, la línea se pierde sin romper la llamada.
- A2: Los ids de participante son aleatorios y no identifican a la persona; se registran recortados a 6 caracteres.

## Criterios de aceptación

- AC1: CUANDO la página se abre sin `?diag=1` y sin `frecu.diag` = `1` en `localStorage` ENTONCES no se escribe nada en `localStorage` bajo `frecu.diag.log` ni se arma el sondeo de 10 s.
- AC2: CUANDO se abre con `?diag=1` (o con `localStorage.setItem('frecu.diag','1')`) ENTONCES cada evento queda como una línea con hora ISO con milisegundos en `frecu.diag.log`, y `window.frecuDiag.dump()` la devuelve y `window.frecuDiag.clear()` la borra.
- AC3: CUANDO el registro pasa del tope (1,5 MB de texto) ENTONCES se descartan las líneas más viejas y se conservan las más nuevas.
- AC4: CUANDO está activo y en la frecu ENTONCES cada 10 s se registra: fase y reconexión de la sesión, latido (beats y pings enviados, hace cuánto el último `beat_ack`, `pong` y mensaje), número de participantes, quién habla (id recortado), visibilidad, `navigator.onLine`, tipo de conexión, y por cada RTCPeerConnection connectionState, iceConnectionState, par de candidatos seleccionado (tipo y protocolo), RTT, jitter, paquetes perdidos y bytes recibidos/enviados.
  - test: manual
- AC5: CUANDO ocurren welcome, alta/cierre o cambio de estado de un enlace, socket abierto/cerrado, suspensión, reconexión, fin de la frecu, respuesta de `/turn` (código HTTP) o un error ENTONCES cada uno tiene su propia línea.
  - test: manual
- AC6: CUANDO se registra cualquier línea ENTONCES no lleva nombres, código de acceso, IPs ni ubicación.

## Diseño

- `guest/diag.ts`: `DiagLog` (almacenamiento y reloj inyectables, tope en caracteres, descarta lo más viejo) y `diagEnabled(search, storage)`; `diag` global que es un no-op mientras no se active. `installDiag()` lo activa al arrancar y expone `window.frecuDiag`.
- `call.ts`: registra eventos de sesión, envuelve `createPeer` (malla y audio compartido) para seguir cada `RTCPeerConnection`, envuelve el `fetch` de `/turn`, cuenta el latido en el socket y arma el sondeo de 10 s solo si `diag.enabled`.
- Los candidatos se resumen a tipo/protocolo; nunca se copian direcciones.

## Archivos

- crear cloud/guest/diag.ts — registro, activación y resumen de getStats sin datos personales
- modificar cloud/guest/call.ts — eventos, enlaces, `/turn`, latido y sondeo de 10 s
- modificar cloud/guest/invitado.ts — activar el registro al arrancar y exponer `window.frecuDiag`
- crear cloud/test/diag.test.ts — tope, apagado por defecto, activación y resumen sin IPs
- modificar cloud/README.md — cómo activarlo y leerlo

## Tareas

- [x] T1: Registro de diagnóstico con tope y activación
  - files: cloud/guest/diag.ts, cloud/test/diag.test.ts
  - ac: AC1, AC2, AC3, AC6
  - verify: cd cloud && npm test && npm run typecheck
- [x] T2: Conectar el registro a la llamada y documentarlo
  - files: cloud/guest/call.ts, cloud/guest/invitado.ts, cloud/README.md
  - ac: AC4, AC5
  - verify: cd cloud && npm test && npm run typecheck

## Riesgos

- R1: getStats cada 10 s en un teléfono viejo — solo corre con el diagnóstico activo.

## Cierre

### Resumen

El invitado web guarda, solo con `?diag=1` (o la marca `frecu.diag`), un registro en `localStorage` (`frecu.diag.log`, tope 1,5 MB) con eventos de sesión, socket, latido, `/turn`, enlaces y un muestreo de getStats; se lee con `frecuDiag.dump()`.

### Desviaciones

- A pedido del coordinador durante T1: muestreo cada 2 s mientras alguien habla (10 s el resto) y, por pista entrante, `audioLevel`, retardo medio del jitter buffer, cortes (`concealmentEvents`), `concealedSamples/totalSamplesReceived`, aceleración/deceleración y bitrate entrante calculado; formato `clave=valor`.
- `call.ts` pasaba de 500 líneas: el diagnóstico de la llamada y el socket del navegador van en `cloud/guest/call_diag.ts` (alcance S1).

### Decisiones

- La marca `frecu.diag` queda guardada al abrir con `?diag=1`, para que siga activo al recargar sin el parámetro; `frecuDiag.off()` la quita.
- Los candidatos ICE solo se resumen a tipo/protocolo; los ids van recortados a 6 caracteres; no se registran mensajes `ice`.

### Pendientes

- AC4 y AC5 se comprueban a mano en la prueba real (no hay prueba automática del cableado en `call.ts`).
- El Worker no se desplegó: lo despliega la persona.
