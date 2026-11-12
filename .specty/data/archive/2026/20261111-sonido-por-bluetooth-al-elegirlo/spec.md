---
kind: standard
---

# Sonido por Bluetooth al elegirlo

## Objetivo

Al elegir los audífonos Bluetooth en la hoja de salida, las voces y el audio compartido suenan por ellos. Hoy en Android la ruta aparece pero suena por el auricular del teléfono, y en iOS el dispositivo ni aparece en la hoja.

## Fuera de alcance

- Estéreo por Bluetooth (A2DP) en la voz: sigue siendo HFP/SCO mono, como ya dice docs/audio.md.
- Audífonos LE Audio que `audio_session` no reconoce en Android (tipos BLE): lo nativo los elige si están, pero la hoja no los muestra si `audio_session` no los lista.
- Elegir «Auricular» en iOS con Bluetooth conectado (iOS sigue mandándolo a los audífonos, como hoy).
- Cambiar la salida del `AudioTrack` propio del audio compartido en Android (`ShareAudioPlayer.kt`).
- Pruebas en teléfonos reales (quedan anotadas en la memoria de Specty).

## Supuestos

- A1: En Android 12 o más, flutter_webrtc 1.6.3 usa `AudioSwitch` heredado de audioswitch, que pide el Bluetooth con `startBluetoothSco` + `setSpeakerphoneOn(false)`; si el enlace SCO no se activa (Samsung, LE Audio), la voz en `MODE_IN_COMMUNICATION` cae al auricular. `AudioManager.setCommunicationDevice` con el dispositivo Bluetooth de `availableCommunicationDevices` sí lo lleva ahí.
  - impacto: alto
- A2: En ese teléfono el audio compartido (`USAGE_MEDIA`) sigue al dispositivo de comunicación mientras la frecu está en `MODE_IN_COMMUNICATION` (por eso hoy también sale por el auricular, que no es una salida de medios); al poner el Bluetooth como dispositivo de comunicación, también suena por él.
  - impacto: alto
- A3: En iOS, `audio_session` solo vuelve a leer los dispositivos al suscribirse y con `newDeviceAvailable`/`oldDeviceUnavailable`; el repositorio de voz (singleton) se suscribe antes de que la sesión pase a `playAndRecord` con Bluetooth permitido, y el cambio de categoría (`categoryChange`) o de altavoz (`override`) no refresca la lista, así que el HFP nunca aparece. flutter_webrtc avisa `onDeviceChange` con esos motivos, así que releer `getDevices()` con cada aviso y al activar la sesión hace que aparezca.
  - impacto: alto
- A4: Con `allowBluetooth`, iOS lista los audífonos como entrada `BluetoothHFP` (`AudioDeviceType.bluetoothSco`) aunque la salida esté forzada al altavoz, y `setSpeakerphoneOnButPreferBluetooth` (sin forzar el altavoz) lleva la salida a ellos.
- A5: Lo que audioswitch cambie por su cuenta después lo corrige el mecanismo actual: cada cambio de audioswitch vuelve a aplicar la ruta elegida (`_reapplyRouteSoon`), que ahora también fija el dispositivo de comunicación.

## Criterios de aceptación

- AC1: CUANDO en Android se elige la ruta Bluetooth ENTONCES, además de audioswitch, se fija el dispositivo de comunicación Bluetooth por el canal nativo `frecu/audio_route` (`setRoute` con `route: bluetooth` y el nombre del Bluetooth de medios conectado, si lo hay), después de pedirlo a audioswitch.
- AC2: CUANDO en Android se elige altavoz o auricular ENTONCES se fija también ese dispositivo de comunicación (`speaker` o `earpiece`; con audífonos de cable, ellos), para que no quede pegado el Bluetooth.
- AC3: CUANDO lo nativo falla o no aplica (Android < 12, sin ese dispositivo, `MissingPluginException`) ENTONCES la ruta se aplica igual con audioswitch, sin error para la persona.
- AC4: CUANDO en iOS flutter_webrtc avisa un cambio de dispositivos o de ruta, o se activa la sesión ENTONCES la lista de dispositivos se vuelve a leer y, si trae los audífonos Bluetooth (HFP), la hoja los muestra y la salida pasa a ellos como al conectarlos.
- AC5: CUANDO en iOS se elige una ruta ENTONCES no se usa el canal nativo de Android.
- AC6: CUANDO se prueba en teléfonos reales (Samsung con audífonos Bluetooth e iPhone con audífonos) ENTONCES voces y audio compartido suenan por los audífonos al elegirlos.
  - test: manual

## Diseño

- `FrecuAudioRoute.kt` (nuevo, instalado en `MainActivity`): canal `frecu/audio_route`, método `setRoute {route, name}`. En Android 12+ busca en `availableCommunicationDevices`: `bluetooth` → `TYPE_BLE_HEADSET`, `TYPE_BLUETOOTH_SCO`, `TYPE_BLE_SPEAKER` (primero el que tenga `productName` igual a `name`); `earpiece` → `TYPE_WIRED_HEADSET`, `TYPE_WIRED_HEADPHONES`, `TYPE_USB_HEADSET` y si no `TYPE_BUILTIN_EARPIECE`; `speaker` → `TYPE_BUILTIN_SPEAKER`. Llama a `setCommunicationDevice` (si ya es ese, nada) y responde `true`; con Android < 12 o sin dispositivo responde `false`. Lo hace en un `post` al hilo principal, detrás de lo que audioswitch dejó en cola.
- `AudioSessionDataSource`: constructor con parámetros con nombre (solo lo crea `voice_provider.dart`, sin argumentos) y dos inyecciones nuevas para pruebas: `communicationRouteSetter` (por defecto el canal `frecu/audio_route`) y la plataforma (`isAndroid`, `isIos`). `setSpeakerphoneOn` y `setSpeakerphoneOnButPreferBluetooth` llaman primero a audioswitch (como hoy) y, en Android, después al canal; los fallos del canal solo se registran. El nombre que se pasa con `bluetooth` es el del primer dispositivo `bluetoothA2dp` de `getDevices()`.
- iOS: `devicesStream` une el de `audio_session` con relecturas de `getDevices()` cada vez que llega `webRtcDeviceChanges` o se llama a `activate()`. Una relectura que falla no emite (no se emite una lista vacía que quite el Bluetooth). En Android `devicesStream` no cambia.
- `VoiceRepositoryImpl` no cambia: sigue llamando a `setSpeakerphoneOn`/`setSpeakerphoneOnButPreferBluetooth` y, en Android, reaplicando la ruta con cada cambio de audioswitch.

## Archivos

- crear android/app/src/main/kotlin/com/frecu/frecu/FrecuAudioRoute.kt — canal `frecu/audio_route` con `setCommunicationDevice` (AC1, AC2, AC3).
- modificar android/app/src/main/kotlin/com/frecu/frecu/MainActivity.kt — instalar `FrecuAudioRoute`.
- modificar lib/features/room/data/datasources/audio_session_datasource.dart — dispositivo de comunicación en Android y relectura de dispositivos en iOS (AC1–AC5).
- crear test/features/room/data/audio_session_datasource_test.dart — pruebas de AC1–AC5 con setters inyectados.
- modificar docs/audio.md — ruteo Bluetooth en Android 12+ y relectura de dispositivos en iOS.

## Tareas

- [x] T1: Dispositivo de comunicación en Android y relectura de dispositivos en iOS
  - files: android/app/src/main/kotlin/com/frecu/frecu/FrecuAudioRoute.kt, android/app/src/main/kotlin/com/frecu/frecu/MainActivity.kt, lib/features/room/data/datasources/audio_session_datasource.dart, test/features/room/data/audio_session_datasource_test.dart, docs/audio.md
  - ac: AC1, AC2, AC3, AC4, AC5, AC6
  - verify: flutter test test/features/room/data/audio_session_datasource_test.dart test/features/room/data/voice_repository_test.dart

## Riesgos

- R1: Fijar el dispositivo de comunicación por fuera de audioswitch puede pelear con él — audioswitch se sigue llamando primero (su estado queda igual que hoy) y lo nativo va detrás en el hilo principal; si audioswitch cambia después, `_reapplyRouteSoon` vuelve a aplicar ambos.
- R2: Releer dispositivos en iOS con cada aviso puede mover la ruta sola — solo cambia si llega o se va un Bluetooth o un cable, igual que hoy; una relectura fallida no emite.
- R3: Sin teléfonos conectados no se puede comprobar el sonido — la lógica queda cubierta con pruebas unitarias y lo que falta probar queda en la memoria de Specty.

## Cierre

### Resumen

En Android 12 o más, después de audioswitch, la ruta elegida se fija también como dispositivo de comunicación (`setCommunicationDevice`) por el canal nativo nuevo `frecu/audio_route` (`FrecuAudioRoute.kt`, instalado en `MainActivity`): `bluetooth` (el del nombre del Bluetooth A2DP que lista `audio_session`, si está), `earpiece` (cable o USB antes que el auricular) y `speaker`. Si no aplica o falla, queda lo de audioswitch. En iOS, `AudioSessionDataSource.devicesStream` vuelve a leer `getDevices()` con cada `onDeviceChange` de flutter_webrtc (incluye cambio de categoría y de altavoz) y al activar la sesión, sin emitir una lista vacía si la lectura falla; así aparecen los audífonos HFP. 9 pruebas nuevas (AC1–AC5), pruebas de voz en verde y el APK de depuración compila.

### Desviaciones

- El constructor de `AudioSessionDataSource` pasó a parámetros con nombre (con formales privados `this._session` y `this._webRtcDeviceChanges`); solo lo crea `voice_provider.dart`, sin argumentos.

### Decisiones

- Se sigue llamando primero a audioswitch para que su estado no cambie respecto a hoy; lo nativo va después, en cola en el hilo principal, y `_reapplyRouteSoon` lo repite si audioswitch cambia de salida.
- No se toca `ShareAudioPlayer.kt`: el audio compartido salía por el auricular, que no es una salida de medios, así que sigue al dispositivo de comunicación (A2).

### Pendientes

- P317: probar en el Samsung con audífonos Bluetooth (voces, audio compartido y volver a altavoz/auricular); si el audio compartido no va al Bluetooth, fijar la salida del `AudioTrack` de `ShareAudioPlayer`.
- P318: probar en un iPhone real que los audífonos aparecen en la hoja y suenan voces y audio compartido.
