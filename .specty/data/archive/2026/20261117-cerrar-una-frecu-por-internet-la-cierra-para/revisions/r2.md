---
kind: standard
epic: 20261117-fiabilidad-de-la-voz-cierre-enlaces-caidos-ptt
slice: C1
---

# Cerrar una frecu por internet la cierra para todos: servidor antes que relé y cierre a propósito en el Worker

## Objetivo

Hoy, al cerrar una frecu por internet, el anfitrión corta el relé antes que su servidor: el `room_closed` nunca llega, el Worker ve una caída, abre la gracia y manda `host_lost`, y un invitado la toma por traspaso. Con este cambio el `room_closed` sale primero por el relé, el relé se cierra con un código de cierre a propósito (`4001`) y el Worker cierra la sala sin gracia, libera el alias y no deja que nadie la retome.

## Fuera de alcance

- Latido del relé del anfitrión y toma de frecu que deshace lo abierto (C6).
- Desplegar el Worker: queda anotado como pendiente.
- Frecus locales: su cierre ya manda `room_closed` por el servidor.

## Supuestos

- A1: El Durable Object recibe en `webSocketClose` el código con que el anfitrión cerró el socket (`4001`, rango 4000–4999 de la aplicación).
  - impacto: alto
- A2: Cada frecu por internet tiene un id nuevo (`CloudConfig.newRoomId()`), así que una sala cerrada a propósito puede rechazar a cualquier anfitrión que llegue después sin afectar a frecus nuevas.
- A3: Los mensajes de un WebSocket llegan en orden: los sobres `msg` con `room_closed` y los `close` de cada invitado llegan al Worker antes que el cierre `4001`.

## Criterios de aceptación

- AC1: CUANDO el anfitrión cierra una frecu por internet ENTONCES su servidor envía `room_closed` por el relé antes de cerrarlo, el invitado de la app pasa a «cerrada» con `host_closed` (no a reconectar ni a traspaso) y el relé se cierra con el código `4001`.
- AC2: CUANDO el Worker recibe el cierre `4001` del anfitrión vigente ENTONCES cierra a todos los invitados sin `host_lost` ni gracia, libera el alias, responde `404` a invitados nuevos y `410` a cualquier anfitrión que llegue después, aunque traiga el mismo secreto y un turno mayor.
- AC3: CUANDO el socket del anfitrión con turno se cierra con otro código ENTONCES el Worker sigue como hoy: `host_lost` a los invitados y gracia para el sucesor.

## Diseño

- App: `_teardownConnection` detiene primero el servidor (que difunde `room_closed` y cierra cada conexión, también las del relé) y después el relé con `stop(closeRoom: true)` si era anfitrión. `CloudRelayDataSource.stop` gana `closeRoom` (por defecto `false`) y cierra el socket con `closedCloseCode = 4001`; las demás llamadas (`takeover`, reinicio del relé) no cambian.
- Worker: `webSocketClose` pasa el código a `onGone`. Si el anfitrión vigente cierra con `HOST_CLOSED_CODE = 4001`, la sala hace lo mismo que con un anfitrión sin turno (cierra a los invitados con `1000`, libera el alias y programa la limpieza de 24 h), borra la gracia y guarda `closed`; `acceptHost` responde `410` mientras esté guardado. La limpieza de 24 h ya borra todo el almacenamiento.
- El invitado web ya trata `room_closed` como «cerrada»; no cambia.
- `docs/protocolo.md` documenta `4001` y el `410`.

## Archivos

- modificar lib/features/room/data/datasources/cloud_relay_datasource.dart — `stop(closeRoom:)` cierra con el código `4001`.
- modificar lib/features/room/data/repositories/room_repository_messages.dart — servidor antes que relé y relé con cierre a propósito.
- crear test/features/room/data/internet_close_test.dart — AC1 con un punto de encuentro falso.
- modificar cloud/src/room.ts — cierre `4001` sin gracia y `410` a anfitriones posteriores.
- crear cloud/test/host_close.test.ts — AC2 y AC3 contra el Durable Object.
- modificar docs/protocolo.md — código `4001` y respuesta `410`.

## Tareas

- [x] T1: Cierre a propósito en el Worker
  - files: cloud/src/room.ts, cloud/test/host_close.test.ts, docs/protocolo.md
  - ac: AC2, AC3
  - verify: cd cloud && npm run typecheck && npm test
- [x] T2: Servidor antes que relé y relé cerrado con 4001 en la app
  - files: lib/features/room/data/datasources/cloud_relay_datasource.dart, lib/features/room/data/repositories/room_repository_messages.dart, test/features/room/data/internet_close_test.dart
  - ac: AC1
  - verify: flutter test test/features/room/data/internet_close_test.dart test/features/room/data/internet_room_test.dart test/features/room/data/internet_handover_test.dart test/features/room/data/cloud_relay_outranked_test.dart

## Riesgos

- R1: Una app anterior al cambio no manda `4001` y sus frecus siguen abriendo la gracia al cerrarse — se corrige al actualizar la app; el Worker sigue aceptando el cierre sin código.
- R2: Si el Worker no se despliega, `4001` se trata como caída y solo mejora el orden en la app (el `room_closed` ya llega) — pendiente anotado de desplegar.

## Cierre

### Resumen

Al cerrar una frecu por internet, la app detiene primero su servidor (el `room_closed` sale por el relé y cada invitado se cierra) y después cierra el relé con el código `4001`. El Durable Object trata ese código del anfitrión vigente como cierre a propósito: cierra a los invitados que queden (`1000`) sin `host_lost` ni gracia, libera el alias y responde `410` a cualquier anfitrión posterior. Cualquier otro cierre sigue siendo una caída con gracia. Verificado con `flutter analyze`, `flutter test` (1552) y `npm run typecheck && npm test` en `cloud/` (264).

### Desviaciones

- En vez de `stop(closeRoom:)`, el relé gana `closeRoom()`: una prueba existente (`room_succession_test.dart`) sobrescribe `stop()` sin parámetros y cambiar su firma la rompía.
- `4001` solo se manda si el servidor seguía en marcha al cerrar: tras pasar la frecu («Que siga sin mí») el servidor ya se detuvo sin `room_closed` y el relé se cierra como antes, para no cerrar la frecu que sigue en otro teléfono. Lo cubre una segunda prueba de AC1.

### Decisiones

- La sala cerrada a propósito guarda `closed` y rechaza anfitriones con `410` hasta la limpieza de 24 h; es seguro porque cada frecu por internet tiene un id nuevo.

### Pendientes

- Desplegar el Worker (anotado en la memoria de Specty).
- Probar en teléfonos reales (C8).
