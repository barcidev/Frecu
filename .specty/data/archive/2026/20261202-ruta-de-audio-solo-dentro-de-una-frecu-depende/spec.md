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

- [x] T1: La ruta de audio solo se aplica dentro de una frecu
  - files: lib/features/room/data/repositories/voice_repository_impl.dart, test/features/room/data/audio_route_outside_room_test.dart, test/features/room/data/voice_mesh_test.dart, test/features/room/data/voice_repository_test.dart
  - ac: AC10
  - verify: flutter test test/features/room/data/audio_route_outside_room_test.dart test/features/room/data/voice_mesh_test.dart test/features/room/data/voice_repository_test.dart test/features/room/data/seat_return_voice_test.dart test/features/room/data/internet_voice_mesh_test.dart test/features/room/data/turn_renewal_voice_test.dart test/features/room/presentation/room_session_test.dart

## Riesgos

- R1: Una ruta pedida justo antes de entrar se recordaría sin aplicarse. Mitigación: `_prepareAudio` aplica `_activeAudioRoute` después de activar la sesión, y la prueba nueva comprueba que entrar con un Bluetooth conectado fuera de la frecu lo aplica.

## Cierre

### Resumen

- `VoiceRepositoryImpl` solo toca la salida de audio del sistema dentro de una frecu (`_inRoom`: `_meshPeerId != null || _audio != null`). Fuera de ella, `setAudioRoute` y el manejador de dispositivos recuerdan la ruta y la emiten sin aplicarla, y la reaplicación por el gestor de audio de WebRTC no se programa. `_prepareAudio` aplica la ruta recordada al entrar (AC10).
- `leaveMesh` cancela `_reapplyRoute` y sube `_routeTicket` en su parte síncrona. Ni la reaplicación de 250 ms pendiente ni un cambio que esperaba en la cola vuelven a fijar la ruta después de `deactivate()` (AC10).
- Prueba nueva `audio_route_outside_room_test.dart`, con 6 casos: sin frecu, tras salir, al entrar, dentro de la frecu, reaplicación pendiente y cola. Las 6 fallaban antes del arreglo por llamadas a `setSpeakerphoneOn` o `setSpeakerphoneOnButPreferBluetooth`. `flutter analyze` no da avisos.

### Desviaciones

- Ninguna respecto al plan.

### Decisiones

- La comprobación va en `_enqueueAudioRoute`, al encolar: cubre a la vez `setAudioRoute` y el temporizador de reaplicación. Lo que ya estaba en cola al salir lo descarta el `_routeTicket`.
- «Dentro de una frecu» incluye el tramo entre `initializeAudio` y `joinMesh` (`_audio` asignado), la misma condición que usan `leaveMesh` y `_handleWelcome`.
- Las pruebas F13 y del reloj de `voice_mesh_test.dart`, y la AC1 de `setAudioRoute` de `voice_repository_test.dart`, comprobaban la ruta aplicada sin frecu, es decir, el comportamiento que corrige este corte. Ahora entran antes a la frecu y mantienen sus comprobaciones.

### Pendientes

- Probar en un Android real: tras salir de la frecu, conectar y desconectar audífonos Bluetooth no cambia el dispositivo de comunicación del sistema (llamadas y otras apps), y al volver a entrar la voz sale por ellos.
- `voice_repository_impl.dart` tiene 673 líneas: la elección y aplicación de la ruta (`setAudioRoute`, la cola, la reaplicación y `_handleAudioDevicesChanged`) se puede sacar a una clase propia en `data/repositories`.
