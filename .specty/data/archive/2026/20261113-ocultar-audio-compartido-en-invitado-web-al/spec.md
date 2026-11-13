---
kind: quick
---

# Ocultar audio compartido en invitado web al caer el anfitrion

## Objetivo

Cuando el anfitrión se cae en el invitado web y la sesión pasa a estado `reconnecting` (`host_lost` o pérdida de socket/pulso con sucesión), ocultar la franja «Audio de <nombre>» y la etiqueta «Comparte audio» bajo su nombre en la malla, y detener/limpiar la reproducción compartida activa hasta que el anfitrión o su sucesor vuelva a compartir.

## Archivos

- modificar cloud/guest/share.ts — añadir `SharedAudio.clear()` para detener el enlace y la salida de audio compartido sin cerrar definitivamente la instancia.
- modificar cloud/guest/call.ts — limpiar el audio compartido al entrar en `reconnecting` y no aceptar ofertas mientras reconecta.
- modificar cloud/guest/ui/room.ts — ocultar la franja y la leyenda «Comparte audio» en la malla cuando `model.reconnecting` es verdadero.
- modificar cloud/test/share.test.ts — añadir pruebas unitarias para la limpieza y ocultación del audio compartido al reconectar.

## Tareas

- [x] T1: Ocultar y limpiar el audio compartido del invitado web al reconectar tras caer el anfitrión
  - files: cloud/guest/share.ts, cloud/guest/call.ts, cloud/guest/ui/room.ts, cloud/test/share.test.ts
  - verify: cd cloud && npm run typecheck && npm test

## Cierre

### Resumen

Oculta la franja y la etiqueta de audio compartido al reconectar tras caer el anfitrión, y limpia la reproducción hasta volver a compartir
