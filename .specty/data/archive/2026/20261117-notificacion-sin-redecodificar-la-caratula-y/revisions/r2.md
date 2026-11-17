---
kind: standard
epic: 20261117-eficiencia-seguridad-del-worker-y-diagnostico
slice: C3
---

# Notificación sin redecodificar la carátula y vigía de zona Wi-Fi por eventos en Android (`room_notification.dart`, `foreground_service_datasource.dart`, `FrecuRoomService.kt`, `HotspotNetworkDetector.kt`; pruebas de `room_notification_test.dart`)

## Objetivo

Que la tarjeta de la frecu en Android no reenvíe ni vuelva a decodificar la carátula en cada refresco (cada segundo mientras se comparte audio propio) y que el vigía de la zona Wi-Fi deje de re-escanear las interfaces cada 5 s: reacciona a los cambios de la zona Wi-Fi y de las redes, con un repaso de respaldo lento. Menos CPU y batería con la frecu abierta, sin cambiar lo que se ve ni oye.

## Fuera de alcance

- Cambiar el aspecto, los textos o los botones de la tarjeta, o cómo se dibuja la carátula (`room_notification_art.dart`).
- La sesión de medios (`FrecuMediaSession.kt`) y iOS (no tiene tarjeta).
- Cambiar qué interfaces cuentan como zona Wi-Fi o cómo se informan a WebRTC.
- Probar en teléfonos reales: lo hace el corte C9.

## Supuestos

- A1: `RoomNotification` ya guarda un PNG por carátula (`_arts`), así que la misma carátula llega a `ForegroundServiceDataSource.show` como el mismo `Uint8List`; la fuente compara por identidad (`identical`) con la última enviada, sin recorrer los bytes.
- A2: El servicio nativo guarda el último contenido en su `companion` mientras vive el proceso; si `update` llega con `keepArt: true` y sin `art`, reutiliza el `Bitmap` del contenido anterior. `start` siempre manda la carátula completa y `stop` borra lo guardado en ambos lados, para que nunca falte.
  - impacto: alto
- A3: Android avisa del encendido y apagado de la zona Wi-Fi con la difusión `android.net.wifi.WIFI_AP_STATE_CHANGED` y del anclaje con `android.net.conn.TETHER_STATE_CHANGED` (constantes ocultas, difusiones del sistema que llegan a un receptor registrado en tiempo de ejecución); además, las redes de Android que ya vigila `NetworkMonitorAutoDetect` pasan por el `ForwardingObserver`. La interfaz tarda un poco en tener IPv4 tras el aviso, así que se mira poco después (≈0,5 s y ≈3 s) y queda un repaso de respaldo cada 30 s.
  - impacto: alto
- A4: El receptor se registra exportado: una difusión falsa de otra app solo provoca un re-escaneo, sin efecto en la voz.

## Criterios de aceptación

- AC1: CUANDO la tarjeta se refresca y la carátula es la misma que la última enviada ENTONCES `ForegroundServiceDataSource` manda `update` sin los bytes (`art` ausente y `keepArt: true`), y Android reutiliza el `Bitmap` ya decodificado; CUANDO la carátula cambia (o pasa a no haber) ENTONCES manda los bytes nuevos (o `art: null`) y se ve la nueva.
- AC2: CUANDO el servicio arranca (también tras pararse y volver) ENTONCES `start` y el primer `update` llevan la carátula completa.
- AC3: CUANDO no cambia la red ENTONCES `HotspotNetworkDetector` no re-escanea cada 5 s: lo hace al cambiar la zona Wi-Fi, el anclaje o las redes de Android, y como respaldo cada 30 s; CUANDO se enciende o apaga la zona Wi-Fi con la frecu abierta ENTONCES la voz sigue igual que hoy.
  - test: manual

## Diseño

- Dart: `ForegroundServiceDataSource` recuerda la última carátula enviada (`_sentArt`, `_artSent`); `show` usa `content.toMap(keepArt: true)` cuando `identical(content.art, _sentArt)`. `startService` (al arrancar) y `stopService` la reinician. `RoomNotificationContent.toMap` gana el parámetro `keepArt` (por defecto `false`, igual que hoy).
- Kotlin: `RoomContent.from(map, previous)` toma `previous?.art` si `map["keepArt"] == true`; si no, decodifica como hoy.
- Kotlin: `HotspotNetworkDetector` registra un `BroadcastReceiver` (zona Wi-Fi y anclaje) y programa `refresh()` a ≈0,5 s y ≈3 s de cada aviso (y de cada `onNetworkConnect`/`onNetworkDisconnect` del `ForwardingObserver`); `RESCAN_MS` pasa a 30 s; `destroy` quita el receptor y lo programado.

## Archivos

- modificar lib/features/room/data/datasources/foreground_service_datasource.dart — no reenviar la carátula si es la misma (`keepArt`).
- modificar lib/features/room/presentation/pages/room_notification.dart — documentar que la misma carátula llega como el mismo PNG (lo que permite comparar por identidad).
- modificar android/app/src/main/kotlin/com/frecu/frecu/FrecuRoomService.kt — reutilizar el `Bitmap` con `keepArt`.
- modificar android/app/src/main/kotlin/com/frecu/frecu/HotspotNetworkDetector.kt — re-escaneo por eventos con respaldo de 30 s.
- modificar test/features/room/presentation/room_notification_test.dart — pruebas de AC1 y AC2.

## Tareas

- [x] T1: La carátula viaja solo cuando cambia y Android reutiliza el Bitmap
  - files: lib/features/room/data/datasources/foreground_service_datasource.dart, lib/features/room/presentation/pages/room_notification.dart, android/app/src/main/kotlin/com/frecu/frecu/FrecuRoomService.kt, test/features/room/presentation/room_notification_test.dart
  - ac: AC1, AC2
  - verify: flutter test test/features/room/presentation/room_notification_test.dart test/features/room/data/foreground_service_datasource_test.dart
- [x] T2: Vigía de la zona Wi-Fi por eventos con respaldo de 30 s
  - files: android/app/src/main/kotlin/com/frecu/frecu/HotspotNetworkDetector.kt
  - ac: AC3
  - verify: cd android && ./gradlew :app:compileDebugKotlin

## Riesgos

- R1: Si el servicio nativo pierde su contenido (proceso nuevo) mientras Dart cree que ya mandó la carátula, la tarjeta se quedaría sin ella — `start` siempre la manda completa y el motor de Flutter vive en el mismo proceso que el servicio, así que no puede quedar uno sin el otro.
- R2: En algún fabricante no llega la difusión de la zona Wi-Fi — el repaso de 30 s y los avisos de redes de Android la acaban viendo; C9 lo prueba en teléfonos reales.

## Cierre

### Resumen

- La tarjeta de la frecu ya no reenvía la carátula si es la misma: `ForegroundServiceDataSource.show` manda `update` con `keepArt: true` y sin bytes, y `FrecuRoomService` reutiliza el `Bitmap` ya decodificado; `start` y `stop` olvidan la última enviada, así que el primer `update` tras arrancar la lleva completa.
- `HotspotNetworkDetector` mira la zona Wi-Fi al recibir `WIFI_AP_STATE_CHANGED`, `TETHER_STATE_CHANGED` o un cambio de redes de Android (a 0,5 s y 3 s), con repaso de respaldo cada 30 s en vez de cada 5 s.
- Verificado: pruebas de `room_notification_test.dart`, `foreground_service_datasource_test.dart`, `foreground_leave_test.dart` y `room_session_test.dart` en verde; `./gradlew :app:compileDebugKotlin` compila.

### Desviaciones

- Ninguna en el código. Las dos pruebas de AC1 tienen su nombre en una línea aparte (`test(\n 'AC1: …'`) por `dart format`, y Specty no las asocia al criterio aunque existen y pasan.

### Decisiones

- La fuente compara la carátula por identidad (`identical`): `RoomNotification` guarda un PNG por carátula, así que la misma llega como el mismo `Uint8List`.
- Los `Runnable` del detector y el `Handler` se declaran antes de `NetworkMonitorAutoDetect`, porque sus avisos pueden llegar mientras se construye.
- El receptor se registra exportado (A4): una difusión falsa solo provoca otra mirada.

### Pendientes

- AC3 (manual): encender y apagar la zona Wi-Fi con la frecu abierta en un Android real y comprobar que la voz sigue; queda para C9.
