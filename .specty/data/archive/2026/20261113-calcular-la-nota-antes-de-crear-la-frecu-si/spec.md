---
kind: quick
---

# Calcular la nota antes de crear la frecu si falta

## Objetivo

Cuando se llama a `RoomNotifier.createRoom` sin `note`, calcular la nota antes de invocar `repository.createRoom` usando `AssignRoomNote` con el reloj del proveedor (`roomClockProvider`, por defecto `DateTime.now`) y `nearbyNotes`, para que el servidor de señalización arranque con ella y quien se una por IP manual la reciba desde el inicio en `welcome` (P138).

## Archivos

- modificar lib/features/room/presentation/providers/room_provider.dart — añadir `roomClock` y calcular `resolvedNote` en `RoomNotifier.createRoom` antes de invocar `repository.createRoom` cuando `note` sea `null`.
- modificar lib/features/room/presentation/providers/room_provider.g.dart — código generado de `roomClockProvider`.
- modificar test/features/room/presentation/room_note_provider_test.dart — inyectar `roomClockProvider`, adaptar los stubs de `createRoom` para recibir `note` y comprobar que `repository.createRoom` recibe la nota calculada cuando `note` viene nula.

## Tareas

- [x] T1: Calcular la nota antes de crear la frecu cuando falta y verificarlo con pruebas unitarias
  - files: lib/features/room/presentation/providers/room_provider.dart, lib/features/room/presentation/providers/room_provider.g.dart, test/features/room/presentation/room_note_provider_test.dart
  - verify: flutter test test/features/room/presentation/room_note_provider_test.dart test/features/room/presentation/room_note_coherence_test.dart && flutter analyze

## Cierre

### Resumen

Calcular resolvedNote antes de invocar repository.createRoom cuando falta la nota (P138)
