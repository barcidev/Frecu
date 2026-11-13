---
kind: quick
---

# Evitar aviso de anfitrion no responde en traspaso voluntario

## Objetivo

Evitar que al recibir o seguir un traspaso voluntario (`host_handover`), los invitados pasen brevemente por `RoomStatus.reconnecting` y muestren la espera ««anfitrión» no responde» antes del aviso «… lleva ahora la frecu». Mientras el invitado sigue el traspaso, la sala pasa a `RoomStatus.connecting` hasta completar la reconexión con quien toma la frecu.

## Archivos

- modificar lib/features/room/data/repositories/room_repository_takeover.dart — pasar a `RoomStatus.connecting()` al seguir un `host_handover` (o al ceder ante un rival / rechazo 409).
- modificar lib/features/room/data/repositories/room_repository_reconnection.dart — mantener `RoomStatus.connecting()` y omitir el aviso de reconexión en `_onReconnectWait` mientras `_following` sea verdadero.
- modificar test/features/room/data/room_handover_test.dart — verificar que los invitados no emiten `RoomStatus.reconnecting` durante el traspaso voluntario.
- modificar test/features/room/presentation/host_silence_test.dart — añadir pruebas de proveedor (`hostSilenceProvider`) y widget (`RoomPage`) verificando que no aparece «no responde» durante el traspaso voluntario antes de «… lleva ahora la frecu».

## Tareas

- [x] T1: Evitar `RoomStatus.reconnecting` y la espera «anfitrión no responde» al seguir un traspaso voluntario, con pruebas de datos, proveedor y widget
  - files: lib/features/room/data/repositories/room_repository_takeover.dart, lib/features/room/data/repositories/room_repository_reconnection.dart, test/features/room/data/room_handover_test.dart, test/features/room/presentation/host_silence_test.dart
  - verify: flutter test test/features/room/data/room_handover_test.dart test/features/room/presentation/host_silence_test.dart

## Cierre

### Resumen

Mantener RoomStatus.connecting al seguir un traspaso voluntario para evitar HostSilence y cubrir con pruebas
