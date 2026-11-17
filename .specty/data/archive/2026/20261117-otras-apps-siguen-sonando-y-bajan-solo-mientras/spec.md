---
kind: standard
epic: 20261117-fiabilidad-de-la-voz-cierre-enlaces-caidos-ptt
slice: C4
---

# Otras apps siguen sonando y bajan solo mientras habla alguien de la frecu

## Objetivo

Hoy entrar a una frecu pausa la música y la navegación de otras apps (Spotify, Maps, Waze): en Android, flutter_webrtc (audioswitch) pide foco `AUDIOFOCUS_GAIN` al abrir el micrófono y `audio_session` pide `gainTransient`; en iOS la categoría `playAndRecord` no se mezcla. Con este cambio esas apps siguen sonando en la frecu y, en Android, bajan solo mientras suena la voz de alguien de la frecu y vuelven a su volumen poco después.

## Fuera de alcance

- Soltar el dispositivo de comunicación y devolver el multimedia silenciado por la escucha propia al salir (C7).
- Que el audio compartido en iPhone vuelva tras una interrupción (C5).
- Bajar otras apps solo durante la voz en iOS: el procesado de voz del sistema (VPIO de WebRTC) ya las baja mientras la frecu está abierta y cambiar `duckOthers` en caliente obliga a reconfigurar la sesión con la voz sonando; se mide en C8.
- Pruebas en teléfonos reales (C8).

## Supuestos

- A1: Con `manageAudioFocus: false` en `Helper.setAndroidAudioConfiguration`, audioswitch deja de pedir y soltar foco, y sigue fijando el modo `MODE_IN_COMMUNICATION` y la ruta; el ajuste llega también a un audioswitch ya creado (`setManageAudioFocus` lo propaga).
  - impacto: alto
- A2: En Android, mientras la app tiene `AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK`, el sistema (8+) baja a las demás apps y no a los reproductores de Frecu (la voz y el audio compartido con `USAGE_MEDIA`, que son de la misma app); al soltarlo, vuelven a su volumen.
  - impacto: alto
- A3: La voz de la frecu «suena» cuando algún par anunció `talk_state` hablando (PTT al aire o voz detectada en micrófono abierto); la voz propia no se oye en el propio teléfono, así que no baja nada.
- A4: En iOS, `mixWithOthers` en la categoría de `audio_session` y en la configuración de WebRTC (`Helper.setAppleAudioConfiguration`) deja sonar a las demás apps; para no perderlo, en iOS el altavoz y la preferencia por Bluetooth se fijan con esa misma configuración y `overrideOutputAudioPort`, no con `Helper.setSpeakerphoneOn` ni `setSpeakerphoneOnButPreferBluetooth`, que reescriben las opciones sin `mixWithOthers`.
  - impacto: alto
- A5: Si quien comparte audio oye una voz, la app que comparte baja un momento y la música compartida puede bajar también para quien la oye, como en una radio; se acepta y se mira en C8.

## Criterios de aceptación

- AC1: CUANDO se activa la sesión de audio en Android ENTONCES flutter_webrtc queda sin manejar el foco (`manageAudioFocus: false`), la sesión se configura con `gainTransientMayDuck` y no se pide foco.
- AC2: CUANDO un par de la frecu empieza a hablar ENTONCES en Android se pide el foco que baja a las demás apps una sola vez aunque hablen varios; CUANDO deja de hablar el último ENTONCES el foco se suelta tras una espera (1 s), y si alguien vuelve a hablar antes, no se suelta.
- AC3: CUANDO se sale de la frecu o se libera la voz ENTONCES el foco se suelta enseguida y no queda una espera pendiente.
- AC4: CUANDO se activa la sesión o se cambia la ruta en iOS ENTONCES la categoría lleva `mixWithOthers` (y `defaultToSpeaker` solo con altavoz o Bluetooth preferido), en `audio_session` y en la configuración de WebRTC, y pedir bajar a las demás apps no cambia nada.
- AC5: CUANDO hay una frecu activa ENTONCES la música y la navegación de otras apps siguen sonando y bajan solo mientras suena una voz de la frecu.
  - test: manual

## Diseño

- `AudioSessionDataSource`:
  - `activate()` en Android: `Helper.setAndroidAudioConfiguration(AndroidAudioConfiguration(manageAudioFocus: false))` antes de abrir el micrófono, `configure` con `androidAudioFocusGainType: gainTransientMayDuck` y sin `setActive(true)`. En iOS, `configure` con `mixWithOthers` además de lo de hoy, `setActive(true)` y la misma categoría a WebRTC.
  - `duckOthers(bool duck)`: en Android `setActive(duck)` (pedir o soltar el foco `gainTransientMayDuck`); en iOS no hace nada.
  - En iOS, los setters por defecto del altavoz y del Bluetooth preferido usan `Helper.setAppleAudioConfiguration` con `iosCategoryOptions(speaker: …)` y `AVAudioSession().overrideOutputAudioPort`.
  - Configuradores de WebRTC inyectables (`androidWebRtcConfigurer`, `appleWebRtcConfigurer`) para las pruebas.
- `OtherAudioDucker` (nuevo, `data/repositories`, como `VoiceLevelSampler`): recibe la función de bajar/soltar y la espera; `update(bool voice)`, `release()`. Las llamadas se encadenan para no cruzar pedir y soltar, y un fallo solo se registra.
- `VoiceRepositoryImpl`: `_setSpeakingPeers` llama a `update(peers.isNotEmpty)`; `leaveMesh` y `dispose` llaman a `release()`. Espera inyectable (`duckRelease`) para las pruebas.

## Archivos

- modificar lib/features/room/data/datasources/audio_session_datasource.dart — foco `gainTransientMayDuck` solo con voz, audioswitch sin foco, `mixWithOthers` en iOS y `duckOthers`
- crear lib/features/room/data/repositories/other_audio_ducker.dart — pedir el foco mientras suena una voz y soltarlo tras una espera
- modificar lib/features/room/data/repositories/voice_repository_impl.dart — conectar los pares que hablan con `OtherAudioDucker` y soltarlo al salir
- crear test/features/room/data/other_audio_focus_test.dart — pruebas de AC1 a AC4
- modificar docs/audio.md — foco de audio y mezcla con otras apps

## Tareas

- [x] T1: Sesión de audio que deja sonar a otras apps y baja solo cuando se le pide
  - files: lib/features/room/data/datasources/audio_session_datasource.dart, test/features/room/data/other_audio_focus_test.dart
  - ac: AC1, AC4
  - verify: flutter analyze && flutter test test/features/room/data/other_audio_focus_test.dart test/features/room/data/audio_session_datasource_test.dart
- [x] T2: Bajar otras apps mientras habla alguien de la frecu y soltarlas tras una espera
  - files: lib/features/room/data/repositories/other_audio_ducker.dart, lib/features/room/data/repositories/voice_repository_impl.dart, test/features/room/data/other_audio_focus_test.dart
  - ac: AC2, AC3
  - verify: flutter analyze && flutter test test/features/room
- [x] T3: Documentar el foco de audio
  - files: docs/audio.md
  - ac: AC5
  - verify: flutter analyze && flutter test

## Riesgos

- R1: Voces cortas seguidas harían subir y bajar la música. Mitigación: soltar el foco 1 s después de la última voz.
- R2: Sin foco propio, otra app que pida foco permanente (una llamada) no avisa a Frecu. Hoy tampoco se escucha esa pérdida; las interrupciones de iOS van en C5.
- R3: El cambio de setters de altavoz en iOS toca la ruta verificada antes (`1e15d19`). Mitigación: replica la lógica de flutter_webrtc (mismas opciones y `overrideOutputAudioPort`) añadiendo solo `mixWithOthers`; se prueba en C8.

## Cierre

### Resumen

Entrar a una frecu ya no pausa la música ni la navegación de otras apps. En Android, flutter_webrtc (audioswitch) queda sin manejar el foco (`manageAudioFocus: false`) y la sesión se configura con `gainTransientMayDuck` sin pedir foco al activarla; `OtherAudioDucker` lo pide con `AudioSessionDataSource.duckOthers(true)` cuando empieza a hablar el primer par (`talk_state`) y lo suelta 1 s después del último, y enseguida al salir o liberar la voz. En iOS la categoría lleva `mixWithOthers` en `audio_session` y en WebRTC, y altavoz, auricular y Bluetooth preferido se fijan con `setAppleAudioConfiguration` y `overrideOutputAudioPort` para no perderlo. Verificado con `flutter analyze` y `flutter test` (pruebas nuevas en `other_audio_focus_test.dart` y `other_audio_ducker_test.dart`). AC5 no se probó en teléfonos.

### Desviaciones

- Las pruebas de T2 van en `test/features/room/data/other_audio_ducker_test.dart` en vez de en `other_audio_focus_test.dart`, para no mezclar la sesión con el control de la espera.

### Decisiones

- En iOS no se alterna `duckOthers`: el procesado de voz (VPIO) ya baja a las demás apps con la frecu abierta y reconfigurar la categoría con la voz sonando podría cortarla; se mide en C8.
- Solo la voz de los pares baja a las demás apps; la propia no suena en el propio teléfono.
- Un fallo al pedir o soltar el foco solo se registra.

### Pendientes

- Probar AC5 en el Samsung, el Xiaomi y un iPhone (C8): música y navegación siguen sonando y, en Android, bajan solo con la voz; en iOS, cuánto las baja el procesado de voz.
- Ver en C8 si la música compartida baja para quien la oye cuando quien comparte oye una voz.
- Comprobar en un iPhone que las rutas (altavoz, auricular, Bluetooth) siguen como antes con los nuevos setters.
