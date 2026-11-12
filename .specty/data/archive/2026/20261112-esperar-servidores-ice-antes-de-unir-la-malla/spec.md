---
kind: quick
---

# Esperar servidores ICE antes de unir la malla de voz por internet

## Objetivo

En una frecu por internet, `RoomNotifier` instancia `VoiceRepositoryImpl` antes de abrir el socket para no perder mensajes tempranos, pero `VoiceRepositoryImpl._handleWelcome` llamaba de inmediato a `joinMesh` con `iceServers` vacío antes de que `RoomNotifier._joinVoice` terminara de pedir las credenciales STUN/TURN; cuando `joinMesh` llegaba después con los `iceServers`, veía el mismo `_meshPeerId` y salía sin aplicarlos a los enlaces ya creados, dejando a dos invitados en redes distintas sin escucharse entre sí. Con este cambio, el primer `welcome` sin sesión de audio iniciada espera al `joinMesh` de la frecu, `VoiceRepositoryImpl` conserva los `iceServers` activos al reconectar con un id nuevo y, si un enlace del mismo par se abrió sin ICE antes de recibirlos, lo rehace con STUN/TURN.

Criterio: al unirse a una frecu por internet donde el `welcome` llega antes de `joinMesh(..., iceServers: ...)`, los `RTCPeerConnection` (tanto las ofertas hacia quienes ya estaban como las respuestas a ofertas recibidas) se crean con los `iceServers` de la frecu y se conservan al reconectar con otro `peerId`.

## Archivos

- modificar lib/features/room/data/repositories/voice_repository_impl.dart — esperar al primer `joinMesh` con `iceServers`, conservarlos al reconectar y rehacer enlaces si llegan después
- crear test/features/room/data/internet_voice_mesh_test.dart — pruebas de `iceServers` en `joinMesh` tras `welcome` y en reconexión con id nuevo

## Tareas

- [x] T1: Esperar y conservar los servidores ICE al unir y reconectar la malla de voz
  - files: lib/features/room/data/repositories/voice_repository_impl.dart, test/features/room/data/internet_voice_mesh_test.dart
  - verify: flutter test test/features/room/data/internet_voice_mesh_test.dart test/features/room/data/voice_mesh_test.dart test/features/room/data/voice_repository_test.dart && flutter analyze

## Cierre

### Resumen

VoiceRepositoryImpl espera el primer joinMesh con iceServers antes de abrir enlaces por welcome, conserva _iceServers al reconectar con un peerId nuevo y rehace los enlaces si llegan servidores ICE para el mismo par.
