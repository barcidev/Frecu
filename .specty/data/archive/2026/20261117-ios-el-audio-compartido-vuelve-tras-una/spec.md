---
kind: standard
epic: 20261117-fiabilidad-de-la-voz-cierre-enlaces-caidos-ptt
slice: C5
---

# iOS: el audio compartido vuelve tras una interrupción o un reinicio de medios

## Objetivo

En un iPhone que recibe audio compartido, el `AVAudioEngine` propio de `StereoPlayoutDevice` se detiene con una llamada, Siri u otra interrupción, o queda inservible si el sistema reinicia los servicios de medios, y hoy solo se reintenta ante un cambio de configuración con `try? engine.start()`. Este cambio hace que el audio compartido vuelva a sonar solo, sin rehacer la negociación WebRTC, y que los fallos al arrancar el motor queden en el registro del sistema.

## Fuera de alcance

- La voz de flutter_webrtc, su `RTCAudioSession` y la sesión `playAndRecord`: no se cambia la categoría ni se activa la sesión desde el audio compartido.
- La configuración de la sesión de audio en Dart (`mixWithOthers`/`duckOthers`, C4).
- Compartir audio desde iOS (sigue sin soportarse).
- Probarlo en un iPhone real (C8).

## Supuestos

- A1: Tras una interrupción, la sesión de la voz la reactiva WebRTC (`RTCAudioSession`) al volver; mientras no esté activa, `engine.start()` falla, así que basta reintentar unas veces con espera creciente.
  - impacto: alto
- A2: Tras `mediaServicesWereResetNotification` los objetos `AVAudioEngine`/`AVAudioSourceNode` anteriores no sirven y hay que crearlos de nuevo; el `RTCAudioDevice` y su delegado de WebRTC siguen válidos, por lo que no hace falta rehacer la negociación.
  - impacto: alto
- A3: `os.Logger` está disponible (destino iOS 15).

## Criterios de aceptación

- AC1: CUANDO en un iPhone que recibe audio compartido termina una interrupción (llamada, Siri, alarma) ENTONCES el motor del audio compartido vuelve a arrancar sin rehacer la negociación, reintentando unas veces si la sesión aún no está activa.
  - test: manual
- AC2: CUANDO el sistema reinicia los servicios de medios mientras se recibe audio compartido ENTONCES se rehace el motor (nodo fuente con su renderer, EQ y volumen) y, si estaba sonando, vuelve a sonar.
  - test: manual
- AC3: CUANDO falla arrancar el motor (al empezar, tras un cambio de configuración, una interrupción o un reinicio) o falla añadir un candidato ICE de recepción ENTONCES el error queda registrado con `Logger` (subsistema `app.frecu`, categoría `share_audio`) en lugar de ignorarse con `try?` o un callback vacío.
  - test: manual

## Diseño

- `StereoPlayoutDevice` observa en `init` `AVAudioSession.interruptionNotification` y `AVAudioSession.mediaServicesWereResetNotification` (y los quita en `deinit`).
- Interrupción `.began`: no hace nada (el motor se detiene solo; `playing` sigue en verdadero). `.ended` (con o sin `shouldResume`): si `playing` y el motor no corre, avisa a WebRTC con `notifyAudioOutputInterrupted` en `dispatchAsync` y llama a `restartEngine`.
- `restartEngine(reason:attempt:)`: `prepare()` + `start()` con `do/catch`; si falla, registra el error y reintenta hasta 5 veces con espera 0,25 s · 2^intento en una cola propia, siempre que siga `playing` y el motor sea el mismo.
- Reinicio de servicios: se separa la construcción del motor de `initializePlayout` en `buildEngine()`; el reinicio hace `teardown()` del motor viejo, `buildEngine()` y, si `playing`, `restartEngine`.
- `configurationChanged` usa `restartEngine` en lugar de `try? engine.start()`; `startPlayout` registra el error del `catch`.
- `ReceiverLink.add` registra el error de `connection.add(candidate)`.
- Un `Logger(subsystem: "app.frecu", category: "share_audio")` compartido en `StereoPlayoutDevice.swift`.

## Archivos

- modificar ios/Runner/StereoPlayoutDevice.swift — observar interrupciones y reinicio de servicios, reconstruir y rearrancar el motor con reintentos y registrar errores.
- modificar ios/Runner/ShareAudioReceiver.swift — registrar el fallo al añadir un candidato ICE.
- modificar docs/audio.md — documentar la recuperación tras interrupciones y reinicio de servicios.

## Tareas

- [x] T1: Recuperar el motor del audio compartido tras interrupción y reinicio de servicios, con errores registrados
  - files: ios/Runner/StereoPlayoutDevice.swift, ios/Runner/ShareAudioReceiver.swift
  - ac: AC1, AC2, AC3
  - verify: flutter build ios --simulator --debug --no-codesign
- [x] T2: Documentar la recuperación en docs/audio.md
  - files: docs/audio.md
  - ac: AC1, AC2, AC3
  - verify: flutter analyze

## Riesgos

- R1: Reintentar mientras la llamada sigue (una interrupción encadenada) gasta los intentos. Mitigación: cada `.ended` reinicia la cuenta, y un cambio de configuración también rearranca.

## Cierre

### Resumen

`StereoPlayoutDevice` observa `interruptionNotification` y `mediaServicesWereResetNotification`. Al terminar una interrupción avisa a WebRTC y rearranca el motor con hasta 5 intentos (0,25 s que se duplica); tras el reinicio de servicios rehace motor, nodo y renderer con el mismo delegado y lo arranca si sonaba, sin renegociar. Los fallos de arranque (inicio, cambio de configuración, interrupción, reinicio) y de candidatos ICE se registran con `Logger` `app.frecu`/`share_audio`. Verificado: compila para simulador (`flutter build ios --simulator --debug --no-codesign`), `flutter analyze` y `flutter test` (1550) en verde.

### Desviaciones

- Ninguna.

### Decisiones

- Se rearranca tras `.ended` aunque no venga `shouldResume`, porque la voz de la frecu sigue activa.
- `PlayoutRenderer` sigue en `StereoPlayoutDevice.swift` (344 líneas): separarlo exige tocar `project.pbxproj` y no aporta a este corte.

### Pendientes

- Probar AC1–AC3 en un iPhone real (llamada, Siri y reinicio de servicios de medios mientras se recibe audio compartido), dentro de C8.
