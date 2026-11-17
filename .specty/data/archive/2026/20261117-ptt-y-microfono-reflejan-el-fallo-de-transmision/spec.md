---
kind: standard
epic: 20261117-fiabilidad-de-la-voz-cierre-enlaces-caidos-ptt
slice: C3
---

# PTT y micrófono reflejan el fallo de transmisión

## Objetivo

Hoy, si el micrófono no se pudo capturar o abrir, el núcleo PTT se ve «al aire» mientras haya un dedo apoyado y el estado de habla dice que se transmite aunque nadie oiga nada. Con este cambio, si la transmisión falla, el núcleo no queda al aire, aparece el aviso de micrófono no disponible que ya existe y el estado de habla sigue en «sin transmitir».

## Fuera de alcance

- El botón de los audífonos y la tarjeta de reproductor de la notificación: siguen llamando a `startTalking` sin aviso en pantalla (el estado de habla sí queda coherente por el repositorio).
- Volver a pedir el permiso de micrófono o reintentar la captura: el aviso sigue llevando a los ajustes.
- Textos nuevos: se reutiliza el aviso `t.room.talk.mic`.

## Supuestos

- A1: `PeerConnectionDataSource.setMicrophoneEnabled` no lanza sin pista local: solo guarda la intención y no hace nada (verificado en el código). Por eso el fallo detectable es «la frecu decidió el micrófono y no hay pista», que `initializeAudio` ya conoce al devolver fallo.
  - impacto: alto
- A2: Si `startTalking` llega antes de que `initializeAudio` termine, se mantiene el comportamiento actual (la pista se habilita al capturarse).
- A3: Las pruebas existentes construyen `PttCore` con `VoidCallback`; se conserva esa firma y el fallo llega al núcleo con un parámetro opcional nuevo.

## Criterios de aceptación

- AC1: CUANDO `initializeAudio` terminó sin micrófono y se llama `startTalking` ENTONCES devuelve un fallo de audio, `watchIsTalking` sigue en `false`, no se habilita el micrófono ni se anuncia `talk_state`.
- AC2: CUANDO abrir el micrófono lanza una excepción al empezar a transmitir ENTONCES `startTalking` devuelve un fallo y el estado de habla queda en `false`.
- AC3: CUANDO se mantiene presionado el núcleo PTT y la transmisión falla ENTONCES el núcleo deja de verse al aire aunque el dedo siga apoyado y aparece el aviso de micrófono no disponible (`mic_notice`).
- AC4: CUANDO en micrófono abierto se toca el núcleo o se elige «Abierto» y la transmisión falla ENTONCES el núcleo sigue en silencio y aparece el aviso de micrófono no disponible.
- AC5: CUANDO, tras un fallo, la transmisión vuelve a salir bien ENTONCES el aviso se va y el núcleo presionado vuelve a verse al aire.

## Diseño

- Repositorio (`VoiceRepositoryImpl`): un indicador `_microphoneMissing` que `_prepareAudio` pone en `true` cuando termina sin pista (o con error) y en `false` cuando la captura sale bien; `leaveMesh` lo limpia. `startTalking` falla con `Failure.audio` si está en `true`, abre el micrófono primero y solo entonces pone `_isTalking = true`, emite y anuncia; ante una excepción deja `_isTalking = false`.
- `PttCore`: parámetro opcional `blocked` (por defecto `false`). Con `blocked`, una presión no se muestra al aire; si pasa a `blocked` con un dedo apoyado, suelta los dedos sin llamar a `onStop` (no se transmitía).
- `MicControlSection`: recibe `micUnavailable` (lo pasa como `blocked`) y `onTransmit(Result<void>)`; envuelve `startTalking`, `toggleMicrophone` (solo cuando abre) y `chooseTalkMode` para entregar el resultado de abrir el micrófono.
- `RoomPage`: con un fallo de transmisión pone `_micUnavailable = true` (muestra `mic_notice`); con un éxito lo limpia.

## Archivos

- modificar lib/features/room/data/repositories/voice_repository_impl.dart — `startTalking` falla sin micrófono y solo marca habla si abrió
- modificar lib/features/room/presentation/widgets/ptt_core.dart — parámetro `blocked` que impide verse al aire
- modificar lib/features/room/presentation/widgets/mic_control_section.dart — callbacks que entregan el `Result` de transmitir
- modificar lib/features/room/presentation/pages/room_page.dart — muestra o quita el aviso de micrófono según el resultado
- modificar docs/audio.md — documentar qué pasa si falla la transmisión
- crear test/features/room/data/mic_failure_voice_test.dart — pruebas del repositorio (AC1, AC2)
- crear test/features/room/presentation/mic_failure_ui_test.dart — pruebas de la pantalla (AC3, AC4, AC5)

## Tareas

- [x] T1: El repositorio solo marca habla si el micrófono se abrió
  - files: lib/features/room/data/repositories/voice_repository_impl.dart, test/features/room/data/mic_failure_voice_test.dart
  - ac: AC1, AC2
  - verify: flutter test test/features/room/data/mic_failure_voice_test.dart test/features/room/data/open_mic_voice_test.dart
- [x] T2: El núcleo y el aviso reflejan el fallo de transmisión
  - files: lib/features/room/presentation/widgets/ptt_core.dart, lib/features/room/presentation/widgets/mic_control_section.dart, lib/features/room/presentation/pages/room_page.dart, docs/audio.md, test/features/room/presentation/mic_failure_ui_test.dart
  - ac: AC3, AC4, AC5
  - verify: flutter test test/features/room/presentation/mic_failure_ui_test.dart test/features/room/presentation/ptt_core_test.dart test/features/room/presentation/talk_flow_test.dart test/features/room/presentation/room_session_test.dart

## Riesgos

- R1: Un `startTalking` que falla tras `initializeAudio` sin micrófono deja de «transmitir en silencio» a la frecu, que ya no ve a esa persona hablando sin voz. Es el comportamiento buscado.

## Cierre

### Resumen

`startTalking` falla con `Failure.audio` cuando `initializeAudio` terminó sin pista de micrófono y solo marca habla tras abrir el micrófono; ante una excepción deja el estado en «sin transmitir». `PttCore` tiene `blocked`: sin micrófono, la presión no se ve al aire. `MicControlSection` entrega a `RoomPage` el resultado de abrir el micrófono (PTT, toque en Abierto y elegir «Abierto»), que muestra `mic_notice` con un fallo y lo quita con un éxito. Verificado con `flutter analyze` sin avisos y `flutter test` completo (1568 pruebas).

### Desviaciones

- `_prepareAudio` también devuelve fallo si la frecu cambió mientras se capturaba el micrófono (antes respondía según la pista de la frecu nueva).

### Decisiones

- El fallo detectable es «la frecu decidió el micrófono y no hay pista», porque `setMicrophoneEnabled` no lanza sin pista; si `startTalking` llega antes de esa decisión, se conserva el comportamiento anterior.
- `PttCore` conserva sus `VoidCallback` para no romper las pruebas existentes; el resultado se entrega por `MicControlSection.onTransmit`.

### Pendientes

- El botón de los audífonos y la tarjeta de la notificación no muestran el aviso si falla la transmisión (el estado de habla sí queda coherente).
- Probar en teléfonos reales con el permiso de micrófono negado (C8).
