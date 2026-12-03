---
kind: standard
epic: 20261202-fluidez-60-fps-y-fallos
slice: C10
---

# Servicio y tarjeta de la frecu sin trabajo repetido ni cierre por `startForeground` (`FrecuRoomService.kt`, `FrecuMediaSession.kt`)

## Objetivo

Mientras alguien habla en PTT o se comparte audio, Dart refresca la tarjeta de la frecu cada segundo y Android rehace todo en cada `update`: recrea 1+N `PendingIntent`, vuelve a mandar `setMetadata` (con la carátula de 512 px) y `setPlaybackState`, y decodifica las carátulas nuevas en el hilo principal. Además, si la app pide `stop` antes de que el servicio pase a primer plano, o `ACTION_START` llega sin contenido, el servicio se detiene sin llamar a `startForeground` y Android cierra la app (`ForegroundServiceDidNotStartInTimeException`). Con este cambio Android solo rehace lo que cambió, decodifica fuera del hilo principal y siempre pasa a primer plano antes de pararse (épica: AC15).

## Fuera de alcance

- El tamaño de la carátula (512 px): la tarjeta la muestra a lo ancho.
- El ritmo de refresco de Dart (un cambio por segundo, `OnAirClock`, `_shareClock`) y el contenido de la tarjeta: con el texto que cambia cada segundo, `setMetadata` sigue yendo cada segundo.
- `MainActivity.kt`, `VolumePtt.kt`, `FrecuHaptics.kt` (C9) y `HotspotNetworkDetector.kt` (C11).
- Cerrar la app desde recientes (`onTaskRemoved`) justo antes del primer `onStartCommand`, y el primer paso a primer plano rechazado por Android (`promote`), que ya funcionan como antes.
- Pruebas en teléfonos reales (las hace la sesión principal en C13) y pruebas unitarias de Kotlin (no hay en el repo).

## Supuestos

- A1: `Bitmap` no redefine `equals`: dos carátulas son iguales solo si son la misma instancia, y Dart ya manda `keepArt` cuando no cambió, así que la misma carátula conserva su instancia.
- A2: Todo `startForegroundService` que Android acepta termina en un `onStartCommand` con `ACTION_START` (el servicio es `START_NOT_STICKY` y no hay otro camino), salvo que muera el proceso.
  - impacto: alto
- A3: Llamar a `stopService` o `stopSelf` mientras falta el `startForeground` de un `startForegroundService` cierra la app en Android 8 o posterior (`bringDownServiceLocked` con `fgRequired`), también si el servicio ya estaba en primer plano por un arranque anterior.
- A4: `PendingIntent.getService` con el mismo código y `FLAG_UPDATE_CURRENT` comparte el mismo token y le cambia los extras: los `PendingIntent` de los botones solo se pueden reutilizar mientras cada posición tenga el mismo id.

## Criterios de aceptación

- AC1: CUANDO llega un `update` con el mismo texto, nota, color, carátula (misma instancia), botones y toque que lo ya mostrado ENTONCES el servicio no vuelve a publicar la notificación, no recrea ningún `PendingIntent` y la sesión de medios no recibe `setMetadata`, `setPlaybackState` ni `setSessionActivity`.
  - test: manual
- AC2: CUANDO solo cambia el texto (p. ej. el tiempo al aire) ENTONCES se publica la notificación y se manda `setMetadata` con el texto nuevo, pero reutilizando los `PendingIntent` y sin `setPlaybackState`; CUANDO cambian los botones ENTONCES se recrean sus `PendingIntent` y va `setPlaybackState`; CUANDO cambia el toque (`tapInvites`) ENTONCES la tarjeta abre lo nuevo.
  - test: manual
- AC3: CUANDO llega una carátula nueva (en `start` o `update`) ENTONCES `BitmapFactory.decodeByteArray` corre en un hilo aparte y el resultado se aplica en el hilo principal al contenido vigente; mientras tanto la tarjeta sigue con la carátula anterior. Una carátula que llega tarde (ya hubo otra, una sin carátula o `stop`) se descarta, y los `update` con `keepArt` que llegan mientras se decodifica se quedan con la nueva al terminar.
  - test: manual
- AC4: CUANDO la app pide `stop` con un `ACTION_START` aún sin atender ENTONCES no se llama a `stopService`: ese `ACTION_START`, ya sin contenido, pasa a primer plano con un contenido vacío y luego se detiene, sin avisar `stopped`, y la app no se cierra; si la app vuelve a llamar a `start` antes, el servicio sigue con la frecu nueva y vuelve a avisar `stopped` si Android lo detiene.
  - test: manual
- AC5: CUANDO llega cualquier `ACTION_START` (con contenido o sin él) ENTONCES el servicio llama a `startForeground` antes de cualquier `stopSelf`, con los tipos de servicio declarados (`microphone`, y `location` o `mediaProjection` si están activos); un botón de una notificación vieja sin frecu se detiene como antes, salvo que falte un `ACTION_START`.
  - test: manual
- AC6: CUANDO se compila con `flutter build apk --debug` ENTONCES compila, y las pruebas de Dart de la notificación (`room_notification_test.dart`, `foreground_service_datasource_test.dart`) siguen en verde.

## Diseño

- `RoomContent` pasa a `data class` (la carátula compara por instancia, A1). `from(map, art)` ya no decodifica: recibe la carátula a mostrar; `decode(bytes)` decodifica aparte.
- Carátula (`FrecuRoomService`, compañero): `read(map, previous)` arma el contenido con la carátula anterior si llega `keepArt` o una nueva; si llega una nueva, sube `artRequest` (`@Volatile`) y la manda a un `Executors.newSingleThreadExecutor()` perezoso; al terminar, `main.post` aplica `content.copy(art = …)` y `render()` solo si `artRequest` no cambió. Sin carátula ni `keepArt`, o con `stop`, también sube `artRequest`; `stop` cierra el hilo (`shutdown`).
- Notificación: el servicio guarda lo último mostrado (`shown`); `render()` no hace nada si el contenido es igual. `openIntent` se guarda por cada valor de `tapInvites` (códigos 1 y 2, extras fijos); los de los botones se guardan con su lista de ids y se recrean todos si cambia (A4).
- `FrecuMediaSession`: recuerda lo último mandado (texto y carátula, botones y `PendingIntent` de la tarjeta) y solo llama a `setMetadata`, `setPlaybackState` o `setSessionActivity` si cambió; lo olvida al crear o soltar la sesión y al apagar el reproductor.
- Arranque y parada: el compañero cuenta los `ACTION_START` pendientes (`pendingStarts`, sube si `startForegroundService` no falla y baja en `onStartCommand`). `stop` no llama a `stopService` mientras haya uno pendiente (A2, A3): ese arranque, sin contenido, pasa a primer plano (`promote` con `RoomContent.empty`) y se detiene. En vez de un intent `ACTION_STOP` (que pediría otro `startForegroundService`, y Android 12+ puede negarlo desde segundo plano), el `ACTION_START` que ya viene hace ese trabajo. Un `ACTION_START` con contenido vuelve a poner `stoppedByApp = false`.

## Archivos

- modificar android/app/src/main/kotlin/com/frecu/frecu/FrecuRoomService.kt — no rehacer la notificación ni los `PendingIntent` sin cambios, carátula fuera del hilo principal, `startForeground` antes de pararse y `stop` sin `stopService` con un arranque pendiente
- modificar android/app/src/main/kotlin/com/frecu/frecu/FrecuMediaSession.kt — `setMetadata`, `setPlaybackState` y `setSessionActivity` solo si cambió
- modificar docs/plataforma.md — `stop` con un arranque pendiente y la tarjeta sin trabajo repetido

## Tareas

- [x] T1: Tarjeta sin trabajo repetido y carátula fuera del hilo principal
  - files: android/app/src/main/kotlin/com/frecu/frecu/FrecuRoomService.kt, android/app/src/main/kotlin/com/frecu/frecu/FrecuMediaSession.kt
  - ac: AC1, AC2, AC3, AC6
  - verify: flutter build apk --debug && flutter test test/features/room/presentation/room_notification_test.dart test/features/room/data/foreground_service_datasource_test.dart
- [x] T2: Primer plano antes de pararse y `stop` con un arranque pendiente
  - files: android/app/src/main/kotlin/com/frecu/frecu/FrecuRoomService.kt, docs/plataforma.md
  - ac: AC4, AC5, AC6
  - verify: flutter build apk --debug && flutter test test/features/room/presentation/room_notification_test.dart test/features/room/data/foreground_service_datasource_test.dart

## Riesgos

- R1: Si un `ACTION_START` aceptado nunca llegara (A2 falsa), un `stop` con ese arranque pendiente dejaría el servicio vivo. Mitigación: el contador solo sube si `startForegroundService` no falla y baja en cada `ACTION_START`; la prueba de C13 abre y cierra la frecu en el SM-S948B.
- R2: Con el texto cambiando cada segundo, `setMetadata` sigue mandando la carátula cada segundo y SystemUI la vuelve a procesar. Mitigación: queda fuera de alcance (el texto debe verse al día); el resto del trabajo repetido se quita.

## Cierre

### Resumen

- T1: la tarjeta solo rehace lo que cambió. `render()` no hace nada si el contenido (`data class`, carátula por instancia) es igual al mostrado; los `PendingIntent` de abrir se crean una vez por `tapInvites` y los de los botones solo si cambian sus ids; `FrecuMediaSession` solo llama a `setMetadata`, `setPlaybackState` y `setSessionActivity` si cambiaron. Una carátula nueva se decodifica en un hilo aparte y se aplica en el principal solo si sigue vigente (`artRequest`).
- T2: todo `ACTION_START` pasa a primer plano antes de cualquier `stopSelf` (con la tarjeta vacía si ya no hay frecu), y `stop` no llama a `stopService` mientras quede un `ACTION_START` sin atender (`pendingStarts`). Documentado en `docs/plataforma.md`.
- Verificado: `flutter build apk --debug` compila y `room_notification_test.dart` y `foreground_service_datasource_test.dart` siguen en verde. AC1–AC5 se comprueban a mano en el teléfono (C13).

### Desviaciones

- En lugar de que `stop` mande un intent `ACTION_STOP` (como sugería el hallazgo), `stop` no para el servicio mientras haya un arranque pendiente: el `ACTION_START` que ya viene pasa a primer plano y se detiene. Así no hace falta otro `startForegroundService`, que Android 12+ puede negar desde segundo plano.

### Decisiones

- `pendingStarts` es un contador (no un booleano) porque la app puede pedir `start` otra vez antes de que llegue el primero; un `ACTION_START` con contenido vuelve a poner `stoppedByApp = false`, porque ahora la misma instancia puede seguir con la frecu nueva tras un `stop`.
- Los `PendingIntent` de los botones se recrean todos si cambia algún id: comparten token por posición y `FLAG_UPDATE_CURRENT` les cambia el id, así que guardarlos por id daría toques equivocados.
- Mientras se decodifica una carátula nueva sigue la anterior, en vez de quedarse sin carátula.

### Pendientes

- `FrecuRoomService.kt` pasa de 400 líneas de código: `RoomContent` (lectura y decodificación del contenido) podría ir a su propio archivo.
- Con el texto cambiando cada segundo (PTT, audio compartido), `setMetadata` sigue mandando la carátula cada segundo (fuera de alcance, R2).
