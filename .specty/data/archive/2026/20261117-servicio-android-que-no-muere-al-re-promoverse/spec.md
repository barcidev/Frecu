---
kind: standard
epic: 20261117-fiabilidad-de-la-voz-cierre-enlaces-caidos-ptt
slice: C7
---

# Servicio Android que no muere al re-promoverse, y ruta de audio y multimedia que se sueltan al salir

## Objetivo

Que la frecu en Android no se corte cuando Android rechaza volver a pasar el servicio a primer plano (al dejar de compartir o al cambiar la ubicación con la pantalla bloqueada), y que al salir de la frecu el teléfono quede como estaba: sin dispositivo de comunicación forzado (Bluetooth SCO o altavoz), sin sensor de proximidad encendido y con el multimedia de vuelta.

## Fuera de alcance

- Probar en teléfonos reales (C8).
- Cambiar los tipos del servicio en primer plano o el manifiesto.
- La ruta de audio en iOS.
- Cambiar cuándo la sala enciende o apaga el sensor de proximidad (`room_proximity.dart`).

## Supuestos

- A1: Si `startForeground` lanza al volver a pasar a primer plano, el servicio sigue en primer plano con los tipos de antes (Android 14+ rechaza la llamada, no quita el primer plano ya dado).
  - impacto: alto
- A2: `AudioManager.clearCommunicationDevice()` (Android 12+) deja que el sistema y audioswitch vuelvan a elegir la salida; antes de Android 12 no se fijó nada y no hay que soltar.
- A3: La marca de multimedia silenciado ya se devuelve en el primer `FrecuShareAudio.install` de cada proceso (`monitor == null`), que corre al crear el motor de Flutter al arrancar la app; no hace falta un `Application` propio. Llamarla en cada `onCreate` podría reactivar el multimedia con una escucha propia viva en el mismo proceso.

## Criterios de aceptación

- AC1: CUANDO el servicio de la frecu ya está en primer plano y falla volver a pasar a primer plano (al quitar `mediaProjection` o al cambiar la ubicación) ENTONCES el servicio sigue vivo con su wake lock, su WifiLock y su notificación, y el fallo queda registrado; solo si falla el primer arranque se detiene.
  - test: manual
- AC2: CUANDO se sale de la frecu o se libera la voz en Android ENTONCES la sesión de audio pide soltar el dispositivo de comunicación (`setRoute` con `none`, que en lo nativo llama a `clearCommunicationDevice`) y, si falla, solo se registra; en iOS no se usa el canal nativo.
- AC3: CUANDO se suelta el motor de Flutter (la app se cierra) ENTONCES el sensor de proximidad y su bloqueo de pantalla quedan apagados, y el multimedia silenciado por la escucha propia vuelve al arrancar la app aunque el proceso haya muerto compartiendo.
  - test: manual

## Diseño

- `FrecuRoomService.promote()`: un campo `foreground` que pasa a `true` cuando `startForeground` funciona. Si fallan todos los intentos y `foreground` ya es `true`, registra el fallo y devuelve `false` sin `stopSelf()`; si es el primer arranque, `stopSelf()` como hoy. `setMediaProjection(false)` sigue devolviendo si quedó sin el tipo.
- `FrecuAudioRoute.setRoute`: `none` → `clearCommunicationDevice()` y `true` (Android 12+).
- `AudioSessionDataSource.deactivate()`: en Android, después de soltar la sesión, `_communicationRouteSetter('none', null)` con el mismo registro de errores que las demás rutas. `leaveMesh` y `dispose` ya llaman a `deactivate()`: `voice_repository_impl.dart` no cambia.
- `FrecuProximity.uninstall()`: apaga el sensor y suelta el bloqueo; `MainActivity.cleanUpFlutterEngine` lo llama.

## Archivos

- modificar android/app/src/main/kotlin/com/frecu/frecu/FrecuRoomService.kt — no detener el servicio si falla una re-promoción
- modificar android/app/src/main/kotlin/com/frecu/frecu/FrecuAudioRoute.kt — ruta `none` que suelta el dispositivo de comunicación
- modificar lib/features/room/data/datasources/audio_session_datasource.dart — soltar el dispositivo de comunicación al desactivar la sesión
- crear test/features/room/data/audio_route_release_test.dart — pruebas de AC2
- modificar android/app/src/main/kotlin/com/frecu/frecu/FrecuProximity.kt — `uninstall` que apaga el sensor
- modificar android/app/src/main/kotlin/com/frecu/frecu/MainActivity.kt — apagar el sensor al soltar el motor
- modificar docs/plataforma.md — re-promoción que no detiene el servicio
- modificar docs/audio.md — soltar el dispositivo de comunicación al salir

## Tareas

- [x] T1: El servicio no se detiene si falla una re-promoción
  - files: android/app/src/main/kotlin/com/frecu/frecu/FrecuRoomService.kt, docs/plataforma.md
  - ac: AC1
  - verify: flutter build apk --debug
- [x] T2: Soltar el dispositivo de comunicación al salir de la frecu
  - files: android/app/src/main/kotlin/com/frecu/frecu/FrecuAudioRoute.kt, lib/features/room/data/datasources/audio_session_datasource.dart, test/features/room/data/audio_route_release_test.dart, docs/audio.md
  - ac: AC2
  - verify: flutter analyze && flutter test test/features/room/data/audio_route_release_test.dart test/features/room/data/audio_session_datasource_test.dart test/features/room/data/other_audio_focus_test.dart
- [x] T3: Apagar el sensor de proximidad al soltar el motor
  - files: android/app/src/main/kotlin/com/frecu/frecu/FrecuProximity.kt, android/app/src/main/kotlin/com/frecu/frecu/MainActivity.kt
  - ac: AC3
  - verify: flutter build apk --debug && flutter test

## Riesgos

- R1: Si A1 fuera falso, el servicio quedaría fuera de primer plano sin saberlo. Mitigación: queda registrado (`Log.e`) y se prueba en C8 con la pantalla bloqueada.
- R2: Soltar el dispositivo de comunicación con otra frecu ya activa. Mitigación: `leaveMesh` solo desactiva la sesión si no empezó otra.

## Cierre

### Resumen

`FrecuRoomService.promote()` recuerda si el servicio ya pasó a primer plano: si una re-promoción falla (al quitar `mediaProjection` o cambiar la ubicación), registra el fallo y conserva el servicio, su wake lock, su WifiLock y la voz; solo el primer arranque fallido hace `stopSelf()`. `AudioSessionDataSource.deactivate()` (que llaman `leaveMesh` y `dispose`) pide en Android la ruta `none`, y `FrecuAudioRoute` la atiende con `clearCommunicationDevice()`. `FrecuProximity.uninstall()` apaga el sensor y su bloqueo de pantalla en `cleanUpFlutterEngine`. Verificado con `flutter analyze`, `flutter test` (prueba nueva `audio_route_release_test.dart`) y `flutter build apk --debug`. AC1 y AC3 quedan para los teléfonos reales (C8).

### Desviaciones

- La nota de `docs/plataforma.md` de T1 no se guardó en su commit; se añadió en T3 con `specty scope add`.
- No se tocó `restoreMedia`: ya corre en el primer `FrecuShareAudio.install` de cada proceso (A3), es decir, al arrancar la app.

### Decisiones

- Soltar el dispositivo de comunicación en `deactivate()` y no en `leaveMesh`: así cubre también `dispose`, y `voice_repository_impl.dart` (que tocan C3 y C6) no cambia.
- No llamar a `restoreMedia` en cada `onCreate`: con el proceso vivo y la escucha propia encendida devolvería el multimedia a destiempo.

### Pendientes

- Probar en teléfonos reales (C8): detener compartir con la pantalla bloqueada en Android 14+ sin que se corte la frecu, y que al salir el Bluetooth SCO o el altavoz forzado se suelten.
