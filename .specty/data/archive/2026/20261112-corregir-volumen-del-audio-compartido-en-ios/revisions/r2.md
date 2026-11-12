---
kind: standard
---

# Corregir volumen del audio compartido en iOS (ShareAudioReceiver)

## Objetivo

Corregir el control de volumen del audio compartido en iOS (`ShareAudioReceiver`) aplicando la ganancia de reproducción directamente en `PlayoutRenderer.render(...)` después de `eq.process(...)`, con una transición suave sin asignaciones en el hilo de render y sin depender de `AVAudioSourceNode.volume`. Además, se extrae `StereoPlayoutDevice` y `PlayoutRenderer` a un archivo dedicado para mantener `ShareAudioReceiver.swift` por debajo del límite de líneas.

## Fuera de alcance

- Cambios en Dart o Android para el cálculo de volumen, silencio o bajada al hablar (ducking).
- Cambios en las curvas o el limitador de `ShareAudioEq.swift`.
- Validación presencial en iPhone físico si no hay un dispositivo conectado durante esta sesión (queda pendiente de prueba manual).

## Supuestos

- A1: La ganancia que recibe `setVolume` desde Dart ya representa la amplitud lineal final (0..1, incluyendo silencio y ducking), por lo que aplicar el factor en `PlayoutRenderer.render(...)` manteniendo `mainMixerNode.outputVolume` y `node.volume` sin atenuación evita duplicar la reducción de volumen.
  - impacto: alto

## Criterios de aceptación

- AC1: CUANDO se ajusta `StereoPlayoutDevice.volume` entre 0 y 1 ENTONCES `PlayoutRenderer.render(...)` escala las muestras estéreo después de `eq.process(...)` hacia la ganancia objetivo con suavizado por muestra y sin asignar memoria en el hilo de render.
- AC2: CUANDO `StereoPlayoutDevice.volume` se establece antes o después de `initializePlayout()` ENTONCES `PlayoutRenderer` inicia con esa ganancia acotada a `0...1` y sin depender de `AVAudioSourceNode.volume`.
- AC3: CUANDO se ejecuta `RunnerTests` en el simulador de iOS ENTONCES las pruebas unitarias comprueban el acotado de `volume`, el escalado en `0`, valor intermedio y `1`, y la rampa suave sin saltos bruscos al cambiar la ganancia.
- AC4: CUANDO se escucha audio compartido en un iPhone físico y se mueve la barra de volumen ENTONCES el volumen sube, baja y se silencia de forma continua sin afectar la voz ni producir clics.
  - test: manual

## Diseño

- Se extraen `StereoPlayoutDevice` y `PlayoutRenderer` de `ios/Runner/ShareAudioReceiver.swift` hacia `ios/Runner/StereoPlayoutDevice.swift`, registrándolo en `ios/Runner.xcodeproj/project.pbxproj`.
- `PlayoutRenderer` recibe la ganancia inicial en `init` y expone `setVolume(_ value: Float)`, sincronizado mediante `os_unfair_lock` en escritura y `os_unfair_lock_trylock` en `render(...)` (mismo patrón no bloqueante que `ShareAudioEq`).
- Después de `eq.process(...)`, `PlayoutRenderer.render(...)` acerca `currentVolume` hacia `targetVolume` muestra a muestra con suavizado exponencial (`tau = 15 ms` a `48 kHz`) y escala ambos canales, eliminando `node.volume = ...` en `StereoPlayoutDevice`.

## Archivos

- modificar ios/Runner/ShareAudioReceiver.swift — mantener `ShareAudioReceiver`, `Arguments` y `ReceiverLink` debajo del límite de líneas.
- crear ios/Runner/StereoPlayoutDevice.swift — alojar `StereoPlayoutDevice` y `PlayoutRenderer` con ganancia suavizada tras `eq.process(...)` y sin depender de `node.volume`.
- modificar ios/Runner.xcodeproj/project.pbxproj — incluir `StereoPlayoutDevice.swift` en el target `Runner`.
- modificar ios/RunnerTests/RunnerTests.swift — añadir pruebas unitarias de volumen y suavizado para `PlayoutRenderer` y `StereoPlayoutDevice`.

## Tareas

- [x] T1: Extraer `StereoPlayoutDevice` y `PlayoutRenderer`, aplicar ganancia suavizada tras `eq.process(...)` sin `node.volume` y cubrir con pruebas en `RunnerTests`
  - files: ios/Runner/ShareAudioReceiver.swift, ios/Runner/StereoPlayoutDevice.swift, ios/Runner.xcodeproj/project.pbxproj, ios/RunnerTests/RunnerTests.swift
  - ac: AC1, AC2, AC3, AC4
  - verify: xcodebuild test -workspace ios/Runner.xcworkspace -scheme Runner -destination 'platform=iOS Simulator,id=E9AA03C3-D2DF-4CC8-8879-CFB221FD21FC' -only-testing:RunnerTests

## Cierre

### Resumen

Se corrigió el control de volumen del audio compartido en iOS aplicando la ganancia suavizada directamente en `PlayoutRenderer.render(...)` después de `eq.process(...)`, sin asignar memoria en el hilo de render y sin depender de `AVAudioSourceNode.volume`. Además, se extrajeron `StereoPlayoutDevice` y `PlayoutRenderer` a `ios/Runner/StereoPlayoutDevice.swift` para mantener `ShareAudioReceiver.swift` por debajo del límite de líneas y se añadieron pruebas unitarias en `ios/RunnerTests/RunnerTests.swift`.

### Desviaciones

- Ninguna respecto al alcance y diseño propuestos.

### Decisiones

- Se eliminó la escritura de `node.volume` (y se dejó `engine.mainMixerNode.outputVolume` en su valor por defecto `1.0`) para evitar doble atenuación y mantener un único punto de control de ganancia en `PlayoutRenderer`.
- Se usó `os_unfair_lock` + `os_unfair_lock_trylock` en `PlayoutRenderer` con suavizado exponencial por muestra (`tau = 15 ms` a `48 kHz`), manteniendo el mismo patrón no bloqueante de `ShareAudioEq`.

### Pendientes

- P331: Validar manualmente en un iPhone físico (AC4) que al mover la barra de volumen del audio compartido la salida sube, baja y se silencia sin clics ni afectar la voz (el dispositivo físico figuraba offline durante esta sesión).
