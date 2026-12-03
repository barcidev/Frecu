---
kind: standard
epic: 20261202-fluidez-60-fps-y-fallos
slice: C7
---

# El audio compartido y la ubicación no pasan a la frecu siguiente (`share_audio_repository_impl.dart`, `location_provider.dart`, `foreground_service_datasource.dart`; sus pruebas)

## Objetivo

Si la frecu se cierra, o se sale de ella, mientras está abierto el permiso de compartir el audio o el de la ubicación, al conceder no empieza a compartir nada, y en la frecu siguiente no se comparte audio ni ubicación sin pedirlo (AC11 de la épica).

## Fuera de alcance

- `foreground_service_datasource.dart` no cambia: `stopService` ya pone `_locationActive = false`; la marca solo pasaba a la frecu siguiente por el `setLocationActive(true)` que llegaba tarde desde la ubicación, y eso se corta en `location_provider.dart`. Solo se añade una prueba que lo fija.
- Probar en teléfonos reales (lo hace C13).
- Textos y avisos de la pantalla: los fallos usan los resultados que ya existen (`failed`).

## Supuestos

- A1: Toda frecu que se cierra o de la que se sale llega al audio compartido como `closed`, `idle` o `room_closed` (que llaman a `_shutdown` y este a `stop`), y a la ubicación como `LocationSharing.stop()` desde la pantalla de la frecu (al cerrarse y al desmontarse).
  - impacto: alto
- A2: `RoomRepository.localParticipantId` es nulo sin frecu (antes del `welcome`, tras salir y tras cerrarse) y se conserva mientras reconecta.
- A3: Si el permiso de captura se concede mientras la frecu reconecta (señalización caída), basta con devolver un fallo de red y soltar la captura: la persona lo vuelve a pedir.

## Criterios de aceptación

- AC1: CUANDO la frecu se cierra, o se sale de ella, con abierto el permiso de captura del audio compartido ENTONCES al conceder se suelta la captura (`stop`), `start` devuelve un fallo sin enviar `share_audio` y en la frecu siguiente (`welcome`) no se comparte ni se ofrece nada; lo mismo si al conceder la señalización no está conectada (pruebas).
- AC2: CUANDO la frecu se cierra, o se sale de ella, con abierto el permiso de ubicación, o mientras arranca el GPS, ENTONCES al conceder no se enciende el GPS (o se apaga de nuevo), `sharing` queda falso y en la frecu siguiente no se comparte la ubicación sin pedirlo (pruebas).
- AC3: CUANDO no hay frecu ENTONCES «Compartir mi ubicación» no pide el permiso ni enciende el GPS; CUANDO se para el servicio en primer plano con la ubicación activa ENTONCES la frecu siguiente arranca sin el tipo `location` (pruebas).
- AC4: CUANDO se comparte el audio o la ubicación dentro de la frecu, se reconecta o se deja de compartir ENTONCES funciona como hoy (las pruebas existentes siguen en verde).

## Diseño

- `ShareAudioRepositoryImpl`: `_stops` sube en cada `stop()`, también sin captura (`_shutdown` llama a `stop`). `_begin` lo guarda antes de `supported()`/`start()`; tras el permiso, si cambió o la señalización no está conectada, llama a `_capture.stop()` y devuelve `Failure.network()` sin tocar `_capturing`, así `_onWelcome` no llama a `_resumeSharing` en la frecu siguiente.
- `LocationSharing`: `_stops` sube en cada `stop()`, aunque no se comparta. `setSharing(on: true)` lo guarda al empezar y comprueba con `_stillInRoom(stops)` (mismo contador, `ref.mounted` y `localParticipantId != null`) antes de pedir el permiso, antes de `startSharing()` y después: si se salió mientras arrancaba, `stopSharing()` (que también quita el tipo `location` del servicio) y `failed`.

## Archivos

- modificar lib/features/share_audio/data/repositories/share_audio_repository_impl.dart — contador de paradas comprobado tras el permiso de captura.
- modificar lib/features/location/presentation/providers/location_provider.dart — contador de paradas y comprobación de la frecu antes y después de encender el GPS.
- modificar test/features/share_audio/data/share_audio_fakes.dart — permiso de captura que espera a la prueba.
- modificar test/features/share_audio/data/share_audio_sender_test.dart — pruebas de AC1.
- modificar test/features/location/presentation/location_sharing_test.dart — pruebas de AC2 y AC3 (permiso y arranque que esperan, sin frecu).
- modificar test/features/room/data/foreground_service_datasource_test.dart — prueba de AC3: parar el servicio quita la ubicación.

## Tareas

- [x] T1: El audio compartido no empieza si la frecu se cerró mientras se pedía el permiso
  - files: lib/features/share_audio/data/repositories/share_audio_repository_impl.dart, test/features/share_audio/data/share_audio_fakes.dart, test/features/share_audio/data/share_audio_sender_test.dart
  - ac: AC1, AC4
  - verify: flutter test test/features/share_audio
- [x] T2: La ubicación no se enciende sin frecu ni tras salir mientras se pedía el permiso
  - files: lib/features/location/presentation/providers/location_provider.dart, test/features/location/presentation/location_sharing_test.dart, test/features/room/data/foreground_service_datasource_test.dart
  - ac: AC2, AC3, AC4
  - verify: flutter test test/features/location test/features/room/data/foreground_service_datasource_test.dart

## Riesgos

- R1: Conceder el permiso de captura durante una reconexión ahora falla (A3). Mitigación: es un fallo de red que la hoja ya muestra; se vuelve a pedir al volver.
