---
kind: standard
---

# Evitar que el invitado se desconecte con la pantalla apagada en Xiaomi

## Objetivo

En una frecu local, un invitado Android con la pantalla apagada (un Xiaomi en las pruebas) pierde el socket por un rato y, tras 5 reintentos en unos 30 s, se rinde: al desbloquearlo aparece «Reconectando» o la frecu cerrada. Con este cambio, el invitado no se rinde mientras la app no está a la vista, el anfitrión espera más a sus latidos antes de soltarlo y, donde Android lo permite, el Wi-Fi no entra en ahorro de energía mientras dure la frecu.

## Fuera de alcance

- Que MIUI/HyperOS mate el proceso (limpieza de memoria al bloquear): no fue el caso reportado; guiar los ajustes del Xiaomi (inicio automático, candado en recientes) queda para otro cambio.
- El plan de caída de las frecus con traspaso (Wi-Fi compartida): sigue con sus pasos y su cierre de siempre.
- Cambiar los 30 s que el anfitrión guarda el lugar (`NetworkConstants.seatHold`, fijado por una prueba aprobada) y el latido del invitado (ping cada 5 s y corte a los 15 s sin mensajes).
- El invitado desde el navegador (TypeScript) y el relé de la nube.

## Supuestos

- A1: El Xiaomi siguió vivo con la frecu en pantalla (el usuario vio «Reconectando» o el aviso de cierre), así que el invitado se rindió en `RejoinLoop` tras perder la red un rato con la pantalla apagada; no lo mató el sistema.
  - impacto: alto
- A2: Con la pantalla apagada o la app en segundo plano, Flutter pasa a `AppLifecycleState.paused` (o `hidden`), y vuelve a `resumed` al desbloquear y verla.
- A3: Desde Android 14, `WIFI_MODE_FULL_HIGH_PERF` se convierte en `WIFI_MODE_FULL_LOW_LATENCY`, que solo rige con la pantalla encendida y la app al frente; el WifiLock solo evita el ahorro de energía del Wi-Fi con la pantalla apagada en Android 13 o anterior. Por eso la solución no depende de él.
- A4: Si el invitado vuelve después de que el anfitrión soltó su lugar, entra con un id nuevo, como ya hace hoy.

## Criterios de aceptación

- AC1: CUANDO un invitado pierde el socket de la frecu y se agotan los intentos de la reconexión mientras la app no está a la vista ENTONCES no se rinde: sigue intentando con la última espera de la serie (15 s en la app) y la frecu no se cierra.
- AC2: CUANDO la app vuelve a la vista mientras el invitado sigue intentando ENTONCES corta la espera en curso, intenta enseguida y vuelve a empezar la serie de intentos (1, 2, 4, 8 y 15 s); solo si esa serie se agota sin volver, la frecu se cierra con `host_unreachable`.
- AC3: CUANDO la app está a la vista, o el invitado sigue el plan de caída de una frecu con traspaso ENTONCES la reconexión se rinde como hoy, al agotar sus intentos o sus pasos.
- AC4: CUANDO un invitado deja de enviar latidos ENTONCES el anfitrión de la app lo da por caído a los 60 s sin mensajes suyos (antes, 15 s) y le guarda el lugar 30 s más; en las pruebas, el plazo sigue siendo `NetworkConstants.peerTimeout`.
- AC5: CUANDO hay una frecu activa en Android ENTONCES el servicio de la frecu, además del bloqueo parcial de CPU, toma un WifiLock `WIFI_MODE_FULL_HIGH_PERF` que suelta al detenerse; si Android no lo da, la frecu sigue sin él.
  - test: manual

## Diseño

- `RejoinLoop.run` recibe `keepTrying` (opcional, solo con el backoff de siempre, sin `waits`). Al agotarse la serie, si `keepTrying()` es verdadero, sigue con la última espera de la serie. Mientras sigue así, la espera se corta en cuanto `keepTrying()` pasa a falso (la consulta de `NetworkReturnWatcher.wait`, que ya corre cada `networkReturnPollInterval`); entonces intenta y, si falla, empieza otra vez la serie desde la primera espera.
- `RoomRepositoryImpl` recibe `keepReconnecting` (opcional, por defecto nadie lo pide) y lo pasa a `RejoinLoop.run` solo sin plan de caída.
- `room_provider.dart` lo conecta con `reconnectsInBackground(WidgetsBinding.instance.lifecycleState)`: verdadero con `paused` o `hidden`. Con `null` (pruebas) o `resumed`/`inactive`, falso.
- `SignalingServerDataSource.guestHeartbeatTimeout` (60 s) es el `peerTimeout` por defecto fuera de las pruebas.
- `FrecuRoomService.kt` toma el WifiLock en `onCreate` y lo suelta en `onDestroy`, junto al wake lock (permiso `WAKE_LOCK`, ya declarado).

## Archivos

- modificar lib/features/room/data/repositories/room_reconnection.dart — `keepTrying` en `RejoinLoop.run`: no rendirse fuera de la vista y volver a la serie al volver a la vista
- modificar lib/features/room/data/repositories/room_repository_impl.dart — parámetro `keepReconnecting` del constructor
- modificar lib/features/room/data/repositories/room_repository_reconnection.dart — pasar `keepReconnecting` a la reconexión sin plan de caída
- modificar lib/features/room/presentation/providers/room_provider.dart — `reconnectsInBackground` y su conexión con el ciclo de vida de la app
- modificar lib/features/room/data/datasources/signaling_server_datasource.dart — `guestHeartbeatTimeout` de 60 s como plazo de latidos del anfitrión fuera de las pruebas
- modificar android/app/src/main/kotlin/com/frecu/frecu/FrecuRoomService.kt — WifiLock mientras dura la frecu
- crear test/features/room/data/background_reconnect_test.dart — pruebas de AC1, AC2, AC3 y AC4
- crear test/features/room/presentation/reconnects_in_background_test.dart — prueba de `reconnectsInBackground` por estado del ciclo de vida
- modificar docs/protocolo.md — latido del anfitrión y reconexión en segundo plano
- modificar docs/plataforma.md — WifiLock del servicio de la frecu y su límite en Android 14+

## Tareas

- [x] T1: El invitado no se rinde fuera de la vista y vuelve a intentar al volver a ella
  - files: lib/features/room/data/repositories/room_reconnection.dart, lib/features/room/data/repositories/room_repository_impl.dart, lib/features/room/data/repositories/room_repository_reconnection.dart, lib/features/room/presentation/providers/room_provider.dart, test/features/room/data/background_reconnect_test.dart, test/features/room/presentation/reconnects_in_background_test.dart, docs/protocolo.md
  - ac: AC1, AC2, AC3
  - verify: flutter test test/features/room/data/background_reconnect_test.dart test/features/room/presentation/reconnects_in_background_test.dart test/features/room/data/room_reconnect_test.dart
- [x] T2: El anfitrión espera 60 s los latidos de un invitado
  - files: lib/features/room/data/datasources/signaling_server_datasource.dart, test/features/room/data/background_reconnect_test.dart, docs/protocolo.md
  - ac: AC4
  - verify: flutter test test/features/room/data/background_reconnect_test.dart test/features/room/data/seat_hold_test.dart test/features/room/data/signaling_server_test.dart
- [x] T3: WifiLock en el servicio de la frecu
  - files: android/app/src/main/kotlin/com/frecu/frecu/FrecuRoomService.kt, docs/plataforma.md
  - ac: AC5
  - verify: flutter build apk --debug

## Riesgos

- R1: Si el anfitrión de verdad desapareció, un invitado con la pantalla apagada sigue intentando cada 15 s hasta que mira el teléfono. Mitigación: es un intento de conexión cada 15 s, con el servicio y el wake lock que la frecu ya lleva; al volver a la vista, la serie normal decide en unos 30 s.
- R2: El anfitrión tarda 60 s más 30 s en sacar a un invitado cuyo teléfono se apagó sin cerrar el socket. Mitigación: quien sale a propósito envía `leave` y sale al instante, y un cierre del socket sigue notándose enseguida.
- R3: Sin el Xiaomi no se puede comprobar que la causa sea esta. Mitigación: queda anotado para probarlo en el Xiaomi con la pantalla apagada varios minutos.

## Cierre

### Resumen

El invitado ya no se rinde mientras la app no está a la vista (pantalla apagada o en segundo plano). Al agotar sus 5 intentos sigue cada 15 s y, al volver a la vista, intenta enseguida y repite la serie antes de cerrar la frecu. El anfitrión de la app espera 60 s sin latidos antes de dar por caído a un invitado. El servicio de la frecu en Android toma un WifiLock `WIFI_MODE_FULL_HIGH_PERF`. `flutter analyze` sin avisos, la suite completa en verde y `flutter build apk --debug` compila.

### Desviaciones

- La lógica de las esperas quedó en una clase privada `_RejoinSeries` dentro de `room_reconnection.dart`, para mantener `RejoinLoop.run` dentro del límite de complejidad.
- Las pruebas de `RejoinLoop` y la de AC4 viven en `background_reconnect_test.dart`; las de AC4 se añadieron en T2, cuando ya existía `guestHeartbeatTimeout`.

### Decisiones

- «Fuera de la vista» es `AppLifecycleState.paused` o `hidden` (`reconnectsInBackground`). Con `inactive` (cortina abierta), `resumed` o sin estado (pruebas), la reconexión se rinde como antes.
- La reconexión sin rendirse solo aplica sin plan de caída. Las frecus con traspaso siguen sus pasos.
- No se cambió `NetworkConstants.seatHold` (30 s, fijado por una prueba aprobada). El anfitrión gana margen con el plazo de latidos (60 s + 30 s antes de `peer_left`), y un invitado que vuelve después entra con un id nuevo.
- El WifiLock es un extra, no la solución: desde Android 14 no actúa con la pantalla apagada.

### Pendientes

- AC5 y el arreglo en conjunto solo se comprueban en teléfonos reales: P345 (Xiaomi con la pantalla bloqueada 10-20 min) y P346 (60 s del anfitrión y batería con el WifiLock).
- Si el Xiaomi aún se cae, mirar logcat y sus ajustes (Inicio automático, candado en recientes). Guiar esos ajustes de MIUI/HyperOS sería otro cambio.
