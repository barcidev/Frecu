---
kind: quick
---

# Aplicar politica relay en ShareAudioReceiver de iOS

## Objetivo

Hacer que la recepción de audio compartido en iOS (`ShareAudioReceiver.swift`) lea `iceTransportPolicy` de los argumentos de `createAnswer` y aplique `config.iceTransportPolicy = .relay` cuando su valor sea `'relay'`, manteniendo la paridad con Android y respetando `FRECU_FORCE_RELAY` al recibir audio compartido.

## Archivos

- modificar ios/Runner/ShareAudioReceiver.swift — leer `iceTransportPolicy` en `Arguments` y aplicarlo al construir la `RTCConfiguration` en `createAnswer`.
- modificar ios/RunnerTests/RunnerTests.swift — añadir pruebas unitarias para `ShareAudioReceiver.configuration(_:)` cubriendo política `"relay"`, ausente y no `"relay"`.

## Tareas

- [x] T1: Aplicar `iceTransportPolicy = .relay` en `ShareAudioReceiver.swift` y cubrir con pruebas en `RunnerTests`
  - files: ios/Runner/ShareAudioReceiver.swift, ios/RunnerTests/RunnerTests.swift
  - verify: xcodebuild test -workspace ios/Runner.xcworkspace -scheme Runner -destination 'platform=iOS Simulator,id=E9AA03C3-D2DF-4CC8-8879-CFB221FD21FC' -only-testing:RunnerTests

## Cierre

### Resumen

Leer iceTransportPolicy en ShareAudioReceiver.swift, aplicar config.iceTransportPolicy = .relay cuando sea 'relay' y cubrir con pruebas en RunnerTests
