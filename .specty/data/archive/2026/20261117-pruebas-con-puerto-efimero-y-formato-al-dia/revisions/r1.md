---
kind: standard
epic: 20261117-eficiencia-seguridad-del-worker-y-diagnostico
slice: C7
---

# Pruebas con puerto efímero y formato al día (`signalingPort: 0` o `port: 0` en `room_repository_test.dart`, `host_rivalry_test.dart`, `room_handover_test.dart`, `room_reconnect_test.dart`, `host_failover_test.dart`, `background_reconnect_test.dart`, `host_silence_test.dart`, `room_session_test.dart` y las demás que abran el servidor; `dart format` de `app_router.dart`, `permissions_page.dart`, `permissions_step.dart` y `permissions_step_test.dart`)

## Objetivo

Que `flutter test` pase aunque el puerto 47800 del Mac esté ocupado (por ejemplo, por una frecu abierta en un simulador iOS): las pruebas que abren el servidor de señalización lo hacen en un puerto efímero. Y dejar con `dart format` al día los archivos de permisos y rutas que estaban sin formatear.

## Fuera de alcance

- Cambiar código de producción: `RoomRepositoryImpl.signalingPort` y `SignalingServerDataSource.start(port:)` ya aceptan 0.
- Las pruebas de traspaso (`host_rivalry_test.dart`, `room_handover_test.dart`, `host_failover_test.dart`, `host_silence_test.dart`) que ya usan un puerto libre buscado al vuelo (`_freePort`/proxy): el sucesor necesita el mismo puerto que el anfitrión, así que no pueden usar 0; solo se formatean las que lo necesitan.
- `room_reconnect_test.dart`, `background_reconnect_test.dart` y `room_session_test.dart`: usan clientes o servidores falsos y no abren el 47800 (verificado con el puerto ocupado).
- `ptt_core.dart`: lo formatea el cambio de menos repintados en la sala.

## Supuestos

- A1: Con el 47800 ocupado por otro proceso, solo fallan `room_repository_test.dart` (17) y `seat_hold_test.dart` (2); el resto de la suite pasa (medido el 2026-11-17: 1574 pasan, 19 fallan).
- A2: Las pruebas que fallan solo dependen del puerto para crear la frecu; los invitados se unen con `room.port`, así que el puerto efímero no cambia lo que comprueban.

## Criterios de aceptación

- AC1: CUANDO el puerto 47800 del Mac está ocupado ENTONCES `room_repository_test.dart` y `seat_hold_test.dart` pasan, porque el anfitrión abre su servidor con `signalingPort: 0`.
- AC2: CUANDO se ejecuta `dart format --output=none --set-exit-if-changed` sobre `app_router.dart`, `permissions_page.dart`, `permissions_step.dart`, `permissions_step_test.dart`, `room_handover_test.dart` y `host_silence_test.dart` ENTONCES no cambia ninguno.

## Archivos

- modificar test/features/room/data/room_repository_test.dart — `signalingPort: 0` en los repositorios que crean la frecu.
- modificar test/features/room/data/seat_hold_test.dart — `signalingPort: 0` en el anfitrión.
- modificar lib/app/router/app_router.dart — `dart format`.
- modificar lib/features/permissions/presentation/pages/permissions_page.dart — `dart format`.
- modificar lib/features/permissions/presentation/widgets/permissions_step.dart — `dart format`.
- modificar test/features/permissions/presentation/permissions_step_test.dart — `dart format`.
- modificar test/features/room/data/room_handover_test.dart — `dart format`.
- modificar test/features/room/presentation/host_silence_test.dart — `dart format`.

## Tareas

- [ ] T1: Puerto efímero en las pruebas que abren el servidor
  - files: test/features/room/data/room_repository_test.dart, test/features/room/data/seat_hold_test.dart
  - ac: AC1
  - verify: flutter test test/features/room/data/room_repository_test.dart test/features/room/data/seat_hold_test.dart
- [ ] T2: Formato al día
  - files: lib/app/router/app_router.dart, lib/features/permissions/presentation/pages/permissions_page.dart, lib/features/permissions/presentation/widgets/permissions_step.dart, test/features/permissions/presentation/permissions_step_test.dart, test/features/room/data/room_handover_test.dart, test/features/room/presentation/host_silence_test.dart
  - ac: AC2
  - verify: dart format --output=none --set-exit-if-changed lib/app/router/app_router.dart lib/features/permissions/presentation/pages/permissions_page.dart lib/features/permissions/presentation/widgets/permissions_step.dart test/features/permissions/presentation/permissions_step_test.dart test/features/room/data/room_handover_test.dart test/features/room/presentation/host_silence_test.dart
