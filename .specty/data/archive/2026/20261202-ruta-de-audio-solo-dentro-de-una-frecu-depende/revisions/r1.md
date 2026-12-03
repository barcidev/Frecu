---
kind: standard
epic: 20261202-fluidez-60-fps-y-fallos
slice: C6
---

# Ruta de audio solo dentro de una frecu, depende de C5 por `voice_repository_impl.dart` (`voice_repository_impl.dart` y sus pruebas)

## Objetivo

Que Frecu no cambie la salida de audio del sistema cuando no hay frecu: hoy, tras salir, conectar audífonos Bluetooth fija el Bluetooth SCO como dispositivo de comunicación de Android hasta la próxima salida, y desconectarlos fija el altavoz. Fuera de la frecu solo se recuerda la ruta elegida, y se aplica al entrar.

## Fuera de alcance

- Cambiar cómo se elige la ruta dentro de la frecu: a mano, por proximidad o al conectar y desconectar audífonos sigue igual.
- `AudioSessionDataSource`, `FrecuAudioRoute.kt` y el ruteo de iOS: no cambian.
- La ruta del audio compartido (`share_audio`).

## Supuestos

- A1: Confirmado en el código (develop 17e713d): `voiceRepositoryProvider` es `keepAlive`, así que el repositorio sigue escuchando `devicesStream` (y en Android `webRtcDeviceChanges`) después de salir. `_handleAudioDevicesChanged` llama a `setAudioRoute` sin mirar si hay frecu, y `_enqueueAudioRoute` acaba en `setSpeakerphoneOn` o `setSpeakerphoneOnButPreferBluetooth`. En Android, esas dos llamadas fijan el dispositivo de comunicación con `_setCommunicationDevice`.
  - impacto: alto
- A2: Confirmado: `leaveMesh` no cancela `_reapplyRoute` ni sube `_routeTicket`, así que una reaplicación de 250 ms pendiente, o un cambio de ruta en cola, vuelve a fijar la ruta después de `deactivate()`.
- A3: «Dentro de una frecu» es `_meshPeerId != null || _audio != null`, la misma condición con la que `leaveMesh` decide soltar la sesión y `_handleWelcome` decide si la voz ya entró. `_prepareAudio` llama a `setAudioRoute(_activeAudioRoute)` cuando `_audio` ya está asignado, así que al entrar aplica la ruta recordada.
  - impacto: alto
- A4: `room_proximity.dart` y la hoja de salidas solo existen en la pantalla de la frecu. Si piden una ruta antes de que la voz entre (frecu por internet que aún pide TURN), queda recordada y `_prepareAudio` la aplica al entrar.

## Criterios de aceptación

- AC10: CUANDO no hay frecu y se conectan o desconectan audífonos ENTONCES Frecu no cambia la ruta de audio del sistema (solo recuerda la elegida y la aplica al entrar); CUANDO se sale ENTONCES una reaplicación pendiente no vuelve a fijar la ruta (prueba).

## Diseño

- `VoiceRepositoryImpl` gana `bool get _inRoom => _meshPeerId != null || _audio != null`.
- `setAudioRoute` sigue guardando `_activeAudioRoute` y emitiéndola. Sin frecu devuelve éxito sin encolar nada: no llama a la sesión de audio.
- `_reapplyRouteSoon` no programa nada sin frecu, y su temporizador vuelve a mirar `_inRoom` antes de encolar.
- `leaveMesh`, en su parte síncrona, cancela `_reapplyRoute` y sube `_routeTicket`: lo que quedaba en cola se descarta.
- `_handleAudioDevicesChanged` no cambia: sus `setAudioRoute` quedan como recuerdo fuera de la frecu.

## Archivos

- modificar lib/features/room/data/repositories/voice_repository_impl.dart — la ruta solo se aplica dentro de una frecu; `leaveMesh` descarta la reaplicación pendiente y la cola
- crear test/features/room/data/audio_route_outside_room_test.dart — sin frecu y tras salir, los audífonos y las reaplicaciones no tocan la ruta del sistema; al entrar se aplica la recordada
- modificar test/features/room/data/voice_mesh_test.dart — las pruebas de salida de audio (F13 y reloj) que verifican la ruta aplicada entran antes a la frecu
- modificar test/features/room/data/voice_repository_test.dart — la prueba AC1 de `setAudioRoute` entra antes a la frecu

## Tareas

- [ ] T1: La ruta de audio solo se aplica dentro de una frecu
  - files: lib/features/room/data/repositories/voice_repository_impl.dart, test/features/room/data/audio_route_outside_room_test.dart, test/features/room/data/voice_mesh_test.dart, test/features/room/data/voice_repository_test.dart
  - ac: AC10
  - verify: flutter test test/features/room/data/audio_route_outside_room_test.dart test/features/room/data/voice_mesh_test.dart test/features/room/data/voice_repository_test.dart test/features/room/data/seat_return_voice_test.dart test/features/room/data/internet_voice_mesh_test.dart test/features/room/data/turn_renewal_voice_test.dart test/features/room/presentation/room_session_test.dart

## Riesgos

- R1: Una ruta pedida justo antes de entrar se recordaría sin aplicarse. Mitigación: `_prepareAudio` aplica `_activeAudioRoute` después de activar la sesión, y la prueba nueva comprueba que entrar con un Bluetooth conectado fuera de la frecu lo aplica.
