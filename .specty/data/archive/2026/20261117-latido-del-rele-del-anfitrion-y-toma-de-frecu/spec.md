---
kind: standard
epic: 20261117-fiabilidad-de-la-voz-cierre-enlaces-caidos-ptt
slice: C6
---

# Latido del relé del anfitrión y toma de frecu que deshace lo abierto si ya no vale

## Objetivo

El anfitrión de una frecu por internet nota en pocos segundos que su conexión con la nube quedó medio abierta (sin cierre, pero sin tráfico) y reconecta el relé, en vez de dejar a sus invitados sin anfitrión hasta que el sistema corte el socket. Y si alguien sale de la frecu mientras su teléfono la está tomando por traspaso, lo que la toma alcanzó a abrir (servidor en el 47800 y relé) se cierra en vez de quedar escuchando o reintentando contra la nube.

## Fuera de alcance

- Cambiar el Worker (`cloud/`): el latido usa ping y pong del protocolo WebSocket, que la nube contesta sola.
- Dejar de reintentar el relé ante rechazos 4xx permanentes distintos del 409 (403, 404): hay pruebas aprobadas que piden seguir reintentando; queda como pendiente.
- Latido del socket de invitado (cliente de señalización) y enlaces de voz (C2).
- Avisar a los invitados locales que alcanzaron a entrar al servidor de una toma abandonada de otra forma que el `room_closed` de siempre.

## Supuestos

- A1: El runtime de Cloudflare contesta los ping del protocolo WebSocket (pong) por su cuenta, también con el Durable Object hibernado, sin despertarlo ni cobrarle mensajes.
  - impacto: alto
- A2: `WebSocket.pingInterval` de `dart:io` cierra el socket (código 1001) si no llega el pong dentro del intervalo, y eso termina el stream del canal: el relé lo trata como una caída y reconecta.
- A3: Un latido cada 5 s (detección entre 5 y 10 s) basta para «pocos segundos» y su costo de datos y batería es despreciable frente a la voz.
- A4: Cuando alguien sale durante la toma, `leaveRoom` ya cierra lo que estaba abierto en ese momento; la fuga es solo lo que la toma abre después (servidor y relé que terminan de abrir tras salir).

## Criterios de aceptación

- AC1: CUANDO la conexión del relé del anfitrión con la nube queda medio abierta (ningún byte pasa en ningún sentido, sin cierre) ENTONCES el relé lo detecta por latido en pocos segundos, avisa que se desconectó y vuelve a conectar con la nube.
- AC2: CUANDO la conexión del relé está sana ENTONCES el latido no la corta: sigue conectado sin reconexiones.
- AC3: CUANDO alguien sale de la frecu mientras su teléfono está abriendo el servidor para tomarla (traspaso por internet) ENTONCES al terminar de abrirse el servidor se cierra y el relé no se abre: nada queda escuchando ni reintentando contra la nube.

## Diseño

- `CloudRelayDataSource` gana `pingInterval` (por defecto 5 s). Su fábrica de canal por defecto pasa a `IOWebSocketChannel.connect(uri, pingInterval: pingInterval)`; la fábrica inyectada en pruebas no cambia. Si el pong no llega, `dart:io` cierra el socket con 1001, el stream termina y `_onDropped` reconecta como con cualquier caída (no es 4000).
- `_takeOver` comprueba la sesión tras `openServer` y tras `openRelay`; si cambió, llama a `_abandonTakeover()` (detiene relé y servidor, en ese orden, como `_release`) y vuelve. En el `catch`, si la sesión cambió, también lo abandona antes de volver.
- Prueba del latido: un proxy TCP entre el relé y una nube falsa que, al «congelarse», deja de pasar bytes sin cerrar nada (conexión medio abierta real).
- Prueba de la toma: un `SignalingServerDataSource` con `start` retenido por una compuerta para salir mientras se abre.

## Archivos

- modificar lib/features/room/data/datasources/cloud_relay_datasource.dart — latido con `pingInterval` en la fábrica por defecto.
- modificar lib/features/room/data/repositories/room_repository_takeover.dart — comprobar la sesión tras cada `await` de la toma y cerrar lo abierto.
- crear test/features/room/data/cloud_relay_heartbeat_test.dart — conexión medio abierta y conexión sana (AC1, AC2).
- crear test/features/room/data/takeover_leave_test.dart — salir durante la toma (AC3).

## Tareas

- [x] T1: Latido del relé del anfitrión
  - files: lib/features/room/data/datasources/cloud_relay_datasource.dart, test/features/room/data/cloud_relay_heartbeat_test.dart
  - ac: AC1, AC2
  - verify: flutter test test/features/room/data/cloud_relay_heartbeat_test.dart test/features/room/data/cloud_relay_outranked_test.dart
- [x] T2: La toma de frecu deshace lo abierto si quien la toma ya salió
  - files: lib/features/room/data/repositories/room_repository_takeover.dart, test/features/room/data/takeover_leave_test.dart
  - ac: AC3
  - verify: flutter test test/features/room/data/takeover_leave_test.dart test/features/room/data/internet_handover_test.dart test/features/room/data/room_handover_test.dart
- [x] T3: Quitar el await innecesario del catch de la toma
  - files: lib/features/room/data/repositories/room_repository_takeover.dart
  - ac: —
  - verify: flutter analyze lib/features/room/data/repositories/room_repository_takeover.dart
  - type: refactor

## Riesgos

- R1: Si la nube no contestara los ping (A1 falso), el relé se cortaría cada 5–10 s. Mitigación: probarlo contra el Worker real en C8 antes de publicar; volver a ping de aplicación si falla.
- R2: Invitados locales que alcanzaron a entrar al servidor de una toma abandonada reciben `room_closed`. Mitigación: la ventana es de milisegundos; queda anotado.

## Cierre

### Resumen

- El relé del anfitrión manda un ping del protocolo WebSocket cada 5 s (`pingInterval` de `IOWebSocketChannel`); sin pong, `dart:io` cierra el socket y el relé reconecta como en cualquier caída. Probado con un proxy TCP que congela la conexión sin cerrarla.
- `_takeOver` comprueba la sesión tras abrir el servidor, tras abrir el relé y en el `catch`; si quien tomaba la frecu ya salió, `_abandonTakeover` detiene relé y servidor. Probado saliendo mientras el servidor se abre.
- Verificado: `flutter analyze` sin avisos y `flutter test` completo en verde.

### Desviaciones

- T3 añadida por ajuste: quitar un `await` innecesario en el `catch` que marcó `flutter analyze` (`unnecessary_await_in_return`).
- `_abandonTakeover` no toca nada si ya hay otra frecu viva (`_live`): el servidor y el relé serían de ella.

### Decisiones

- Latido con ping del protocolo y no de aplicación: no hay que cambiar ni desplegar el Worker.
- Al abandonar la toma se usa `stop()` del relé (no `closeRoom()` con 4001): quien sale no cierra la frecu para los demás.

### Pendientes

- P367: comprobar en teléfono real contra el Worker desplegado que la nube contesta los ping del relé (A1).
- P368: el relé sigue reintentando ante 4xx permanentes distintos del 409.
- P369: invitados locales que alcanzaron a entrar a una toma abandonada reciben `room_closed`.
