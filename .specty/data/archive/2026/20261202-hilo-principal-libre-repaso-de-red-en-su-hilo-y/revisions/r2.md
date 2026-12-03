---
kind: standard
epic: 20261202-fluidez-60-fps-y-fallos
slice: C11
---

# Hilo principal libre: repaso de red en su hilo y vibración en iOS (`HotspotNetworkDetector.kt`, `ios/Runner/AppDelegate.swift`)

## Objetivo

Que el hilo principal no pierda frames por trabajo de red o de audio que no le toca: en Android, el repaso de la zona Wi-Fi propia (recorrer las interfaces y preguntar a `ConnectivityManager`, cada 30 s y a los 0,5 s y 3 s de cada cambio de red) pasa a un hilo propio; en iOS, el permiso de vibrar con el micrófono abierto se pide al servidor de audio una vez por sesión de audio y no en cada vibración.

## Fuera de alcance

- La vibración en Android (`FrecuHaptics.kt`, C9), `MainActivity.kt`, `VolumePtt.kt`, `FrecuRoomService.kt` y `FrecuMediaSession.kt` (C9, C10).
- Cambiar qué cuenta como zona Wi-Fi, los plazos del repaso (30 s, 0,5 s, 3 s) o los patrones de vibración.
- El primer repaso del constructor de `HotspotNetworkDetector`: lo hace WebRTC al crear el detector, no el temporizador del hilo principal.
- `ios/Podfile.lock` (C12).

## Supuestos

- A1: El observador de red de WebRTC acepta avisos desde cualquier hilo: en el AAR `io.github.webrtc-sdk:android:150.7871.04`, `NetworkMonitor` los reenvía a los observadores nativos bajo `synchronized`, sin comprobar el hilo (el nativo los pasa a su hilo de red), y `NetworkMonitorAutoDetect` ya los manda desde el hilo de `ConnectivityManager` (registra sus callbacks sin `Handler`).
- A2: El permiso de vibrar durante la grabación se mantiene mientras la sesión de audio no cambie de categoría, no se interrumpa y no se reinicien los servicios de medios.
  - impacto: alto
- A3: `AVAudioSession` avisa los cambios de categoría con `routeChangeNotification` y motivo `.categoryChange`, también los que hace la propia app (WebRTC o `audio_session`).

## Criterios de aceptación

- AC1: CUANDO cambia la red, o toca el repaso de respaldo de cada 30 s, ENTONCES `HotspotNetworkDetector` recorre las interfaces y consulta a `ConnectivityManager` en un `HandlerThread` propio y no en el hilo principal; los avisos a WebRTC salen de ese hilo, ninguno sale tras soltar el detector, y al soltarlo el hilo termina; `flutter build apk --debug` compila.
  - test: manual
- AC2: CUANDO la app vibra varias veces en iOS dentro de la misma sesión de audio ENTONCES `setAllowHapticsAndSystemSoundsDuringRecording(true)` se llama una sola vez; CUANDO la sesión cambia de categoría, se interrumpe o se reinician los servicios de medios ENTONCES la vibración siguiente lo vuelve a fijar, y otros cambios de ruta no; si fijarlo falla, se reintenta en la vibración siguiente (XCTest en `RunnerTests`).
- AC3: CUANDO se ejecuta XCTest (`-only-testing:RunnerTests`) en el simulador ENTONCES todas las pruebas pasan, las de antes y las nuevas.

## Diseño

- Android: `handler` pasa de `Looper.getMainLooper()` a un `HandlerThread` propio creado antes de `inner` (sus avisos pueden llegar mientras se construye); `destroy()` quita los repasos pendientes y cierra el hilo con `quitSafely()`. `refresh()` sigue `@Synchronized` y no avisa a WebRTC si el detector ya se soltó. El receptor de difusiones sigue en el hilo principal: solo programa el repaso. Si `NetworkMonitorAutoDetect` falla al construirse, el hilo se cierra antes de propagar el error.
- iOS: una clase pequeña, `HapticsDuringRecording`, recuerda bajo `NSLock` si ya fijó el permiso; lo vuelve a pedir tras `routeChangeNotification` con `.categoryChange`, `interruptionNotification` o `mediaServicesWereResetNotification` (observadores con `queue: nil`, como `StereoPlayoutDevice`). Recibe el centro de avisos y la acción de fijar el permiso para probarla sin la sesión real. `FrecuHaptics.play` la usa en lugar de llamar a la sesión en cada vibración.

## Archivos

- modificar android/app/src/main/kotlin/com/frecu/frecu/HotspotNetworkDetector.kt — el repaso de la zona Wi-Fi en un `HandlerThread` propio
- modificar ios/Runner/AppDelegate.swift — `HapticsDuringRecording`: el permiso de vibrar fijado una vez por sesión de audio
- modificar ios/RunnerTests/RunnerTests.swift — XCTest de `HapticsDuringRecording`

## Tareas

- [x] T1: Repaso de la zona Wi-Fi en su propio hilo
  - files: android/app/src/main/kotlin/com/frecu/frecu/HotspotNetworkDetector.kt
  - ac: AC1
  - verify: flutter build apk --debug
- [x] T2: Permiso de vibrar una vez por sesión de audio, con XCTest
  - files: ios/Runner/AppDelegate.swift, ios/RunnerTests/RunnerTests.swift
  - ac: AC2, AC3
  - verify: xcrun swiftc -parse ios/Runner/AppDelegate.swift ios/RunnerTests/RunnerTests.swift

## Riesgos

- R1: Si iOS soltara el permiso sin cambiar de categoría (A2 falsa), la vibración volvería a callarse con el micrófono abierto. Mitigación: probarlo en un iPhone con una frecu abierta; si pasa, añadir el aviso que lo suelte a `HapticsDuringRecording`.
- R2: La verificación de T2 solo comprueba la sintaxis: XCTest necesita los Pods, y su instalación cambia `ios/Podfile.lock` (de C12). Mitigación: XCTest se ejecuta a mano antes de completar T2 y `ios/Podfile.lock` se restaura.

## Cierre

### Resumen

En Android, `HotspotNetworkDetector` hace sus repasos de la zona Wi-Fi (cada 30 s y a los 0,5 s y 3 s de cada cambio de red) en un `HandlerThread` propio, creado antes de `NetworkMonitorAutoDetect` y cerrado con `quitSafely()` al soltar el detector; `refresh()` no avisa a WebRTC si ya se soltó. `flutter build apk --debug` compila. En iOS, `HapticsDuringRecording` fija el permiso de vibrar durante la grabación una vez por sesión de audio y lo vuelve a pedir tras un cambio de categoría, una interrupción o el reinicio de los servicios de medios; `FrecuHaptics.play` lo usa. XCTest (`-only-testing:RunnerTests`, iPhone 17 Pro Max) pasa los 12 casos, 3 de ellos nuevos.

### Desviaciones

- AC3 no tiene una prueba con su id: es la ejecución de XCTest, hecha a mano antes de completar T2 (TEST SUCCEEDED). La verificación de T2 solo comprueba la sintaxis, como prevé R2; `ios/Podfile.lock` se restauró tras instalar los Pods.

### Decisiones

- A1 confirmada en el AAR 150.7871.04: `NetworkMonitor` reenvía los avisos bajo `synchronized` sin comprobar el hilo, y `NetworkMonitorAutoDetect` registra sus callbacks sin `Handler`, así que ya avisaba desde el hilo de `ConnectivityManager`. No hace falta volver a publicar el resultado en el hilo principal.
- `HapticsDuringRecording` no retiene el candado mientras llama al servidor de audio: cuenta las sesiones y solo marca como fijada la sesión en la que empezó, así un cambio de categoría a mitad de la llamada obliga a fijarlo otra vez.
- Si `NetworkMonitorAutoDetect` falla al construirse, el hilo se cierra antes de propagar el error (WebRTC sigue con su detector de siempre).

### Pendientes

- P453: oír en un iPhone que la vibración sigue con el micrófono abierto tras varias vibraciones y al pasar a otra frecu (supuesto A2).
- AC1 a mano: la voz por la zona Wi-Fi propia al encenderla o apagarla con la frecu abierta en un Android real (ya anotado en P379 y P380).
- P454: `ios/Runner/AppDelegate.swift` tiene 464 líneas de código y mezcla canales; propuesta de dividirlo por canal.
