---
kind: standard
epic: 20261202-fluidez-60-fps-y-fallos
slice: C9
---

# Android: vibración en API 24–25 y limpieza al deslizar desde recientes (`FrecuHaptics.kt`, `MainActivity.kt`, `VolumePtt.kt`, `LocalHotspot.kt`, `FrecuWifi.kt`)

## Objetivo

En Android 7.x (API 24–25, el `minSdk` efectivo de Flutter) la app se cierra con la primera vibración (`VibrationEffect`, API 26) y al entrar como invitado por red local (`registerNetworkCallback` con `Handler`, API 26): ambos lanzan un `Error` que `MethodChannel` no atrapa. Además, al deslizar la app desde recientes con una frecu abierta, el proceso sigue vivo y quedan el volumen remoto del botón para hablar, la zona Wi-Fi local al aire y la app atada a la red de la frecu. Con este cambio la app vibra y entra en Android 7.x sin cerrarse, y al soltar el motor de Flutter suelta también esas tres cosas (épica: AC13 y AC14).

## Fuera de alcance

- `FrecuRoomService.kt` y `FrecuMediaSession.kt` (corte C10): `VolumePtt` suelta su volumen con su `stopSession()`, que ya llama a `FrecuMediaSession.setVolumeProvider(ctx, null)`.
- Otros usos de APIs ≥ 26 fuera de los cinco archivos del título.
- Pruebas en teléfonos reales (las hace la sesión principal en C13) y pruebas unitarias de Kotlin (no hay en el repo).

## Supuestos

- A1: `cleanUpFlutterEngine` corre cuando Android destruye la actividad al deslizarla desde recientes, como ya asume la limpieza de `FrecuShareAudio`, `FrecuRoomService` y `FrecuProximity`.
- A2: Sin motor no hay frecu (el servidor y la voz viven en Dart): la zona Wi-Fi local y la atadura a la red de la frecu no sirven sin él.
  - impacto: alto
- A3: `Vibrator.vibrate(long[], int, AudioAttributes)` (API 21, obsoleto en 26) mantiene en Android 7.x el uso de aviso de comunicación que hoy da `AudioAttributes`.

## Criterios de aceptación

- AC1: CUANDO la app vibra (cualquier patrón) en Android 7.x ENTONCES vibra con el patrón de esperas y pulsos, sin `VibrationEffect`, y la app no se cierra; en Android 8 o posterior vibra igual que antes.
  - test: manual
- AC2: CUANDO un invitado entra a una frecu por red local en Android 7.x ENTONCES `route` sigue la red del anfitrión con `registerNetworkCallback` sin `Handler` (sus avisos pasan al hilo principal) y la app no se cierra; en Android 8 o posterior registra con el `Handler` principal, como antes.
  - test: manual
- AC3: CUANDO se desliza la app desde recientes con una frecu abierta y el botón de volumen para hablar activo ENTONCES `VolumePtt` queda desactivado, sin oyente de eventos, y la sesión de medios suelta su volumen remoto: los botones de volumen vuelven a cambiar el volumen del sistema.
  - test: manual
- AC4: CUANDO se desliza la app desde recientes con la zona Wi-Fi local al aire, o encendiéndose, ENTONCES `LocalHotspot` la apaga (si se enciende después, la cierra al llegar) y no queda nadie esperando su respuesta.
  - test: manual
- AC5: CUANDO se desliza la app desde recientes con la app atada a la red de la frecu ENTONCES `FrecuWifi.release` quita sus peticiones y avisos de red y desata el proceso: el teléfono vuelve a su Wi-Fi y a su red por defecto.
  - test: manual
- AC6: CUANDO se suelta el motor sin frecu abierta, sin zona Wi-Fi ni red atada, o en Android 7.x ENTONCES la limpieza no hace nada y no falla.
  - test: manual

## Diseño

- `FrecuHaptics.vibrate`: si `SDK_INT < O`, `@Suppress("DEPRECATION") vibrator.vibrate(timings, -1, atributos)` con los mismos `AudioAttributes` (`USAGE_NOTIFICATION_COMMUNICATION_REQUEST`) y vuelve; si no, el camino actual con `VibrationEffect`.
- `FrecuWifi.route`: `registerNetworkCallback(request, callback, main)` solo desde Android 8; antes, `registerNetworkCallback(request, callback)` y los avisos pasan al hilo principal con un `onMain`, que descarta los de un aviso que ya no es el vigente (`routeCallback !== callback`).
- `FrecuWifi.release(context)` pasa a público y usa el contexto de la aplicación; ya es seguro si no había nada (sin avisos y `bind(null)` no hace nada si no estaba atada).
- `VolumePtt.uninstall()`: `enabled = false`, `stopSession()` y `sink = null`.
- `LocalHotspot.uninstall()`: `channel = null`, `pending = null` y `stop()`; `onStarted` cierra al llegar la reserva si ya no hay canal (se soltó el motor mientras se encendía). KDoc: la red vive con el motor, no con el servicio.
- `MainActivity.cleanUpFlutterEngine` llama a `VolumePtt.uninstall()`, `LocalHotspot.uninstall()` y `FrecuWifi.release(this)` junto a las limpiezas actuales.

## Archivos

- modificar android/app/src/main/kotlin/com/frecu/frecu/FrecuHaptics.kt — vibrar sin `VibrationEffect` en Android 7.x
- modificar android/app/src/main/kotlin/com/frecu/frecu/FrecuWifi.kt — `registerNetworkCallback` sin `Handler` en Android 7.x y `release` público
- modificar android/app/src/main/kotlin/com/frecu/frecu/VolumePtt.kt — `uninstall()` que suelta el volumen y el oyente
- modificar android/app/src/main/kotlin/com/frecu/frecu/LocalHotspot.kt — `uninstall()` que apaga la red, también si se estaba encendiendo, y KDoc
- modificar android/app/src/main/kotlin/com/frecu/frecu/MainActivity.kt — llamar a las tres limpiezas en `cleanUpFlutterEngine`

## Tareas

- [x] T1: Vibración y red del invitado sin APIs de Android 8 en Android 7.x
  - files: android/app/src/main/kotlin/com/frecu/frecu/FrecuHaptics.kt, android/app/src/main/kotlin/com/frecu/frecu/FrecuWifi.kt
  - ac: AC1, AC2
  - verify: flutter build apk --debug
- [x] T2: Soltar volumen, zona Wi-Fi local y red de la frecu al soltar el motor
  - files: android/app/src/main/kotlin/com/frecu/frecu/VolumePtt.kt, android/app/src/main/kotlin/com/frecu/frecu/LocalHotspot.kt, android/app/src/main/kotlin/com/frecu/frecu/FrecuWifi.kt, android/app/src/main/kotlin/com/frecu/frecu/MainActivity.kt
  - ac: AC3, AC4, AC5, AC6
  - verify: flutter build apk --debug

## Riesgos

- R1: Sin pruebas de Kotlin ni teléfono con Android 7.x, la corrección solo se verifica compilando y leyendo el código — anotarlo como pendiente para C13.
- R2: `MainActivity.kt` puede cruzarse con C10 si ese corte también lo toca — cambio puntual en `cleanUpFlutterEngine` para que la fusión sea sencilla.

## Cierre

### Resumen

En Android 7.x la app ya no se cierra al vibrar (`FrecuHaptics` usa `vibrate(timings, -1, AudioAttributes)` sin `VibrationEffect`) ni al entrar como invitado por red local (`FrecuWifi.route` registra sin `Handler` y pasa los avisos al hilo principal). Al soltar el motor de Flutter, `MainActivity.cleanUpFlutterEngine` llama a `VolumePtt.uninstall()`, `LocalHotspot.uninstall()` y `FrecuWifi.release()`, todos sin efecto si no había nada activo. Verificado compilando (`flutter build apk --debug`) y leyendo el código; no hay pruebas de Kotlin.

### Desviaciones

- Ninguna respecto al plan. Frente a los hallazgos de partida, se añadió el fallo de `registerNetworkCallback` con `Handler` (API 26) en `FrecuWifi.route`, que también cerraba la app en Android 7.x en cada entrada de invitado por red local.

### Decisiones

- En Android 7.x la vibración usa la variante con `AudioAttributes` (API 21) para seguir siendo aviso de comunicación, no la de solo patrón.
- `onMain` descarta avisos de un `route` ya soltado o reemplazado (`routeCallback !== callback`), porque antes de Android 8 llegan desde otro hilo y pueden llegar tarde.
- `LocalHotspot.uninstall()` deja el canal en `null` y `onStarted` cierra la red que llegue después: si se deslizaba la app mientras se encendía, quedaba al aire.
- `FrecuWifi.release` usa el contexto de la aplicación aunque lo llame la actividad.

### Pendientes

- P444: probar en teléfono real (C13) la limpieza al deslizar desde recientes.
- P445: probar vibración y entrada de invitado en Android 7.x (sin teléfono ni emulador con Android 7).
