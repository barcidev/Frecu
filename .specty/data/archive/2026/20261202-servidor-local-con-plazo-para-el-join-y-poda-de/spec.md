---
kind: standard
epic: 20261202-fluidez-60-fps-y-fallos
slice: C8
---

# Servidor local con plazo para el `join` y poda de `CodeGuard` (`signaling_server_datasource.dart`, `signaling_connection.dart`; sus pruebas)

## Objetivo

El servidor de señalización del anfitrión deja de acumular conexiones y direcciones durante una frecu larga: cierra a los 10 s una conexión que no envía un `join` aceptado, cierra al detenerse las que aún no se unieron, y el bloqueo por códigos incorrectos (`CodeGuard`) olvida las direcciones cuyos intentos ya vencieron.

## Fuera de alcance

- El relé de la nube (`cloud_relay_datasource.dart`) y el Worker: el plazo se aplica en el servidor a toda conexión que entra por `accept`, sin cambiar cómo llega.
- Las reglas del bloqueo (5 códigos incorrectos en 1 minuto bloquean la dirección 1 minuto) y del `host_probe`: no cambian.
- El latido y el `peerTimeout` de quienes ya se unieron.

## Supuestos

- A1: 10 s sobran para que un cliente legítimo (la app o el invitado web por el relé) envíe su `join`: ambos lo envían en cuanto abre el socket.
  - impacto: alto
- A2: El plazo vale para toda conexión de `accept`, local o del relé: el contrato es el mismo («hasta su `join` aceptado, todo lo demás se ignora»). Cerrar una conexión del relé ya avisa `close` al Durable Object.
- A3: Basta podar `CodeGuard` en cada consulta (`admits`, que llega con cada `join` y cada `host_probe`): el registro queda acotado a las direcciones que fallaron dentro del último `lockout`, sin depender del watchdog.
- A4: Comprobado en el código actual: `HttpServer.close(force: true)` no cierra un WebSocket ya establecido (se probó con `shelf_io` y `shelf_web_socket`), así que hoy un socket sin `join` sigue abierto tras `stop()`; y `_isLockedOut` solo poda los intentos de la dirección consultada y nunca quita su entrada.

## Criterios de aceptación

- AC1: CUANDO una conexión al servidor no envía un `join` aceptado dentro de `joinTimeout` (10 s por defecto, configurable en el constructor) ENTONCES el servidor la cierra, aunque haya enviado otros mensajes antes; antes del plazo sigue abierta.
- AC2: CUANDO una conexión envía un `join` aceptado antes del plazo ENTONCES sigue abierta pasado el plazo y su participante sigue en la frecu.
- AC3: CUANDO se detiene el servidor (`stop`) con conexiones que aún no enviaron `join` ENTONCES las cierra y cancela sus plazos.
- AC4: CUANDO `CodeGuard.admits` se consulta después de que vencieron (más de `lockout`) los intentos fallidos de unas direcciones ENTONCES esas direcciones salen del registro (`trackedAddresses`) y solo quedan las que tienen intentos vigentes; el bloqueo sigue igual: 5 códigos incorrectos desde una dirección la bloquean (rechaza incluso el código correcto, sin afectar a otras) y, pasado `lockout`, la admite.

## Diseño

- **Plazo del `join`.** `SignalingServerDataSource` recibe `this.joinTimeout = const Duration(seconds: 10)`, como `codeLockout`. Un mapa `_unjoined` (conexión → `Timer`) guarda cada conexión de `accept` hasta su `join` aceptado. El temporizador, si la conexión sigue en el mapa, la quita, lo anota en el registro y la cierra. El `join` aceptado (cuando `_beforeJoin` devuelve un id), `onDone` y `onError` la quitan y cancelan su temporizador. Un `join` rechazado o un `host_probe` ya cierran la conexión; si el cierre tarda, el plazo la vuelve a cerrar (cerrar dos veces no hace daño).
- **`stop()`.** Cancela los temporizadores de `_unjoined`, vacía el mapa y cierra esas conexiones con el mismo tope de 1 s que las de `_clientChannels`.
- **`CodeGuard`.** Recibe un reloj opcional `DateTime Function()? now` (por defecto `DateTime.now`) para probarlo sin esperas reales. `admits` poda primero todo el registro: quita los intentos anteriores a `now - lockout` y las direcciones que quedan sin intentos. `_isLockedOut` solo cuenta. `int get trackedAddresses` dice cuántas direcciones tienen intentos vigentes.
- **Pruebas.** El servidor se abre en `127.0.0.1` con puerto 0 (efímero), nunca en el 47800. Los plazos del servidor se acortan con `joinTimeout` (cientos de ms) y `CodeGuard` usa un reloj falso, así que nada espera 10 s ni 1 minuto reales. Los sockets crudos usan `WebSocketChannel.connect` (dependencia directa) y `jsonEncode` del `join`.
- **Docs.** `docs/protocolo.md` (Control de acceso del anfitrión) anota el plazo de 10 s, el cierre en `stop()` y que las IP con intentos vencidos se olvidan.

## Archivos

- modificar lib/features/room/data/datasources/signaling_server_datasource.dart — `joinTimeout`, registro `_unjoined` con su plazo, y cierre de esas conexiones en `stop()`
- modificar lib/features/room/data/datasources/signaling_connection.dart — `CodeGuard` con reloj inyectable, poda en `admits` y `trackedAddresses`
- crear test/features/room/data/signaling_join_deadline_test.dart — pruebas del plazo del `join` y del cierre en `stop()` (AC1–AC3)
- crear test/features/room/data/code_guard_test.dart — pruebas de la poda y del bloqueo con reloj falso (AC4)
- modificar docs/protocolo.md — plazo del `join`, cierre en `stop()` y poda del bloqueo

## Tareas

- [x] T1: Plazo de 10 s para el `join` y cierre en `stop()` de las conexiones sin `join`, con sus pruebas
  - files: lib/features/room/data/datasources/signaling_server_datasource.dart, test/features/room/data/signaling_join_deadline_test.dart, docs/protocolo.md
  - ac: AC1, AC2, AC3
  - verify: flutter test test/features/room/data/signaling_join_deadline_test.dart test/features/room/data/signaling_server_test.dart test/features/room/data/signaling_access_test.dart test/features/room/data/host_probe_test.dart
- [x] T2: Poda de `CodeGuard` con reloj inyectable, con sus pruebas
  - files: lib/features/room/data/datasources/signaling_connection.dart, test/features/room/data/code_guard_test.dart, docs/protocolo.md
  - ac: AC4
  - verify: flutter test test/features/room/data/code_guard_test.dart test/features/room/data/signaling_access_test.dart test/features/room/data/host_probe_test.dart

## Riesgos

- R1: Un cliente muy lento (red mala por el relé) no llega a enviar el `join` en 10 s y se le cierra — el cliente ya reintenta la conexión, y 10 s es varias veces lo que tarda un `join` normal.
- R2: Pruebas de tiempo inestables en una máquina cargada — los plazos de las pruebas dejan margen (la comprobación de «aún abierta» se hace muy por debajo del plazo, y la espera del cierre llega hasta 3 s).

## Cierre

### Resumen

`SignalingServerDataSource` da a cada conexión de `accept` (local o del relé) un plazo `joinTimeout` (10 s, configurable) para su `join` aceptado: un `Timer` en `_unjoined` la cierra si vence, y el `join` aceptado, `onDone` y `onError` lo cancelan. `stop()` cancela esos plazos y cierra también las conexiones sin `join`, que antes quedaban abiertas (`HttpServer.close(force: true)` no cierra un WebSocket ya establecido). `CodeGuard` recibe un reloj inyectable, poda en cada `admits` los intentos vencidos y las direcciones sin intentos, y expone `trackedAddresses`. Pruebas nuevas `signaling_join_deadline_test.dart` (AC1–AC3, puerto 0, plazos de cientos de ms) y `code_guard_test.dart` (AC4, reloj falso), vistas fallar antes del cambio; pasan junto con las 423 pruebas de `test/features/room/data`. `docs/protocolo.md` anota el plazo, el cierre en `stop()` y la poda.

### Desviaciones

- Ninguna.

### Decisiones

- El plazo vale para toda conexión de `accept`, también las del relé, porque el contrato («hasta su `join` aceptado, todo lo demás se ignora») es el mismo; cerrar una del relé ya avisa `close` al Durable Object.
- La poda de `CodeGuard` va en `admits` y no en el watchdog: queda dentro de la clase, se prueba sin servidor y acota el registro a las direcciones que fallaron en el último `lockout`.
- Sin `fake_async` (solo es dependencia transitiva): el tiempo se inyecta con `joinTimeout` y el reloj de `CodeGuard`.

### Pendientes

- `signaling_server_datasource.dart` sigue con unas 469 líneas de código (ya superaba el aviso de 300 antes de este cambio); no se dividió aquí.
