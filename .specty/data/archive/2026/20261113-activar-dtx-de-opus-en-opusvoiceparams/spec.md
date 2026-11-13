---
kind: quick
---

# Activar DTX de Opus en opusVoiceParams

## Objetivo

Activar la transmisión discontinua de Opus (`usedtx=1`) en `opusVoiceParams` para reducir el tráfico de audio en silencio cuando la conexión pasa por relé TURN (P329), sin modificar `opusMusicParams`.

## Archivos

- modificar lib/features/room/data/datasources/opus_sdp.dart — añadir `'usedtx': '1'` a `opusVoiceParams`
- modificar test/features/room/data/opus_sdp_test.dart — actualizar los SDP esperados y cubrir `usedtx=1` en voz
- modificar test/features/room/data/opus_music_sdp_test.dart — actualizar `_voice` esperado para incluir `usedtx=1` sin afectar música
- modificar test/features/room/data/opus_negotiation_test.dart — actualizar `_added` esperado con `usedtx=1` en negociación de voz

## Tareas

- [x] T1: Activar `usedtx=1` en `opusVoiceParams` y actualizar pruebas de SDP de voz
  - files: lib/features/room/data/datasources/opus_sdp.dart, test/features/room/data/opus_sdp_test.dart, test/features/room/data/opus_music_sdp_test.dart, test/features/room/data/opus_negotiation_test.dart
  - verify: flutter test test/features/room/data/opus_sdp_test.dart test/features/room/data/opus_music_sdp_test.dart test/features/room/data/opus_negotiation_test.dart

## Cierre

### Resumen

Activar usedtx=1 en opusVoiceParams sin modificar opusMusicParams y actualizar pruebas de SDP de voz
