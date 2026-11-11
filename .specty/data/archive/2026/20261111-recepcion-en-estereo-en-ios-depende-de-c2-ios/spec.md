---
kind: standard
epic: 20261111-compartir-el-audio-del-telefono-en-android
slice: C6
---

# Recepción en estéreo en iOS, depende de C2 (`ios/Runner/ShareAudioReceiver.swift` con la segunda fábrica y el `RTCAudioDevice` sobre `AVAudioEngine`, registro del canal `frecu/share_audio` en `AppDelegate.swift`, y `docs/audio.md`)

## Objetivo

En iPhone, quien está en una frecu oye en estéreo y con calidad de música el audio que comparte otra persona desde Android, en una pista aparte de las voces y con su propio volumen. Para eso iOS recibe ese audio con una segunda fábrica de WebRTC, nativa y de solo recepción, que lo reproduce con `AVAudioEngine` dentro de la sesión de audio de la voz, sin tocar la voz de flutter_webrtc.

## Fuera de alcance

- Compartir audio desde iPhone: `supported` responde `false` y los métodos de envío no están implementados.
- La parte en Dart (envolver el canal, llamar a `createAnswer`, ajustar la respuesta con `tuneOpusMusic`, la entrada en 1 s y la bajada al 25 %): es de C4.
- La pantalla (franja, deslizador, aviso, isla, malla): es de C5.
- Cambiar la categoría, el modo o las opciones de la sesión de audio de la voz, o reactivarla.
- Tocar la voz de flutter_webrtc, su `AudioManager`, su `RTCAudioSession` o la cadena del micrófono (`WindFilter`, `VoiceEq`).
- Pruebas automáticas de Swift: se verifica compilando y en un iPhone real.

## Supuestos

- A1: WebRTC-SDK 150.7871.04 deja crear una segunda `RTCPeerConnectionFactory` en el mismo proceso con `initWithEncoderFactory:decoderFactory:audioDevice:` y un `RTCAudioDevice` propio. Con él, WebRTC no crea su módulo de audio de iOS, así que no toca la `RTCAudioSession` ni la unidad VPIO de la voz.
  - impacto: alto
- A2: Ese `RTCAudioDevice` pide la reproducción con `getPlayoutData` en PCM de 16 bits intercalado, con la frecuencia y los canales que declara (`deviceOutputSampleRate` 48 000, `outputNumberOfChannels` 2). El módulo de WebRTC adapta los tramos de 10 ms al número de muestras que se le pida.
  - impacto: alto
- A3: Un enlace de solo recepción cuya respuesta local lleva `stereo=1` decodifica Opus en dos canales, y la mezcla del módulo de audio los entrega en estéreo a `getPlayoutData`.
  - impacto: alto
- A4: Un `AVAudioEngine` con un `AVAudioSourceNode` puede arrancar dentro de la sesión `playAndRecord` ya activa de la voz (con la unidad VPIO de flutter_webrtc en marcha) sin cambiarle la categoría ni reactivarla, y sale por la misma ruta que la voz.
  - impacto: alto
- A5: Dart (C4) llama primero a `createAnswer` y después a `setLocalAnswer` para el mismo `peerId`; los `addIce` que lleguen antes de que exista el enlace se guardan y se aplican al crearlo.

## Criterios de aceptación

- AC10: CUANDO alguien empieza a compartir audio desde Android y Dart llama en un iPhone a `createAnswer` con la oferta y luego a `setLocalAnswer` ENTONCES el iPhone abre un enlace de solo recepción en su segunda fábrica, emite sus candidatos con eventos `{type: ice, peerId, candidate, sdpMid, sdpMLineIndex}` por `frecu/share_audio/events` y el audio compartido se oye en el iPhone.
  - test: manual
- AC11: CUANDO quien escucha en iPhone mueve el volumen o silencia (Dart llama a `setVolume` con un valor de 0 a 1) ENTONCES solo cambia el volumen del audio compartido en ese iPhone: las voces no cambian y no se envía nada.
  - test: manual
- AC18: CUANDO se escucha en iPhone audio compartido ENTONCES suena en estéreo (los dos canales llegan distintos a la salida, cuando la salida es estéreo), con banda completa y por la misma salida que la frecu, mientras las voces siguen por flutter_webrtc sin cambios.
  - test: manual
- AC19: CUANDO Dart llama en iPhone a `supported` ENTONCES responde `false`, y CUANDO llama a `start`, `createOffer`, `setLocalOffer`, `setRemoteAnswer`, `setSending` o `stop` ENTONCES responde «no implementado».
  - test: manual
- AC20: CUANDO Dart llama a `closePeer` para el último enlace ENTONCES el enlace se cierra y el `AVAudioEngine` del audio compartido se detiene, sin cortar la voz.
  - test: manual

## Diseño

- **Canal.** `ShareAudioReceiver.install(messenger:)` registra el `FlutterMethodChannel` `frecu/share_audio` y el `FlutterEventChannel` `frecu/share_audio/events`, como `FrecuProximity`. `AppDelegate` lo instala con su propio registrador (`FrecuShareAudio`). Respuestas:
  - `supported` → `false`.
  - `createAnswer {peerId, sdp, iceServers}`: cierra un enlace previo de ese `peerId`, crea el enlace (plan unificado, `iceServers` como lista de `{urls, username?, credential?}`, `urls` texto o lista), le pone la oferta como descripción remota, aplica los candidatos guardados y devuelve el SDP de la respuesta sin ajustar.
  - `setLocalAnswer {peerId, sdp}`: pone la respuesta ya ajustada por Dart como descripción local; responde `null`.
  - `addIce {peerId, candidate, sdpMid, sdpMLineIndex}`: lo aplica, o lo guarda si el enlace aún no tiene descripción remota.
  - `closePeer {peerId}`: cierra el enlace y olvida sus candidatos.
  - `setVolume {volume}`: fija la ganancia (0..1) del nodo de salida; se recuerda para cuando arranque.
  - Los de envío: `FlutterMethodNotImplemented`.
  - Errores: `FlutterError` con código `failed` y el mensaje de WebRTC.
- **Fábrica.** Una sola `RTCPeerConnectionFactory`, perezosa, creada con `initWithEncoderFactory: nil, decoderFactory: nil, audioDevice: StereoPlayoutDevice()`. Sin video. Los candidatos salen del delegado del enlace al hilo principal y de ahí al `FlutterEventSink`.
- **`StereoPlayoutDevice` (`RTCAudioDevice`).**
  - Declara 48 000 Hz y 2 canales de salida; la duración del búfer y la latencia salen de `AVAudioSession.sharedInstance()` sin cambiarla.
  - No graba: `initializeRecording` y `startRecording` responden `NO`, y nunca llama a `deliverRecordedData`.
  - `initializePlayout` crea un `AVAudioEngine` con un `AVAudioSourceNode` en Float32 estéreo no intercalado a 48 kHz conectado al mezclador principal; `startPlayout` lo arranca y `stopPlayout` lo detiene.
  - El bloque del nodo pide a `getPlayoutData` los tramos en Int16 intercalado (un búfer de trabajo reservado de antemano, sin reservar memoria en el hilo de audio) y los separa en los dos canales Float. Si no hay delegado, entrega silencio.
  - La ganancia es el `volume` del nodo fuente (`AVAudioMixing`), solo del audio compartido.
  - Con `AVAudioEngineConfigurationChange` (cambio de ruta), avisa al módulo con `notifyAudioOutputInterrupted` y vuelve a arrancar el motor si estaba sonando.
- **Sesión.** No se llama a `setCategory`, `setMode` ni `setActive`: el motor sale por la sesión `playAndRecord` que abre la voz.

## Archivos

- crear ios/Runner/ShareAudioReceiver.swift — canal `frecu/share_audio`, segunda fábrica de solo recepción y `StereoPlayoutDevice` sobre `AVAudioEngine`.
- modificar ios/Runner/AppDelegate.swift — instalar `ShareAudioReceiver` con su registrador.
- modificar ios/Runner.xcodeproj/project.pbxproj — añadir `ShareAudioReceiver.swift` al grupo y a las fuentes del target Runner.
- modificar docs/audio.md — documentar la recepción del audio compartido en iOS y sus límites.

## Tareas

- [x] T1: Receptor estéreo nativo en iOS y registro del canal
  - files: ios/Runner/ShareAudioReceiver.swift, ios/Runner/AppDelegate.swift, ios/Runner.xcodeproj/project.pbxproj
  - ac: AC10, AC11, AC18, AC19, AC20
  - verify: flutter build ios --simulator --debug
- [x] T2: Documentar la recepción en iOS
  - files: docs/audio.md
  - ac: AC18
  - verify: grep -q "frecu/share_audio" docs/audio.md

## Riesgos

- R6: La unidad VPIO de la voz puede bajar el volumen del resto del audio de la app («ducking» de otro audio), y un `AVAudioEngine` aparte podría sonar bajo, cortarse o cambiar la ruta. Mitigación: el motor no toca la sesión y se reinicia en cada cambio de configuración. Verificar en un iPhone con altavoz, cable y audífonos Bluetooth, con una canción de prueba con canales izquierdo y derecho distintos; si VPIO lo baja demasiado, configurar su `OtherAudioDuckingConfiguration` sería otro cambio en la voz.
- R11: La sesión de la voz es `playAndRecord` con Bluetooth de llamada (HFP): en audífonos Bluetooth la salida es mono y de banda estrecha, y en el auricular también es mono. El estéreo solo llega donde la ruta es estéreo (cable, y el altavoz en los iPhone que lo hagan estéreo en llamada). Lograrlo en Bluetooth exigiría A2DP y cambiar la sesión de la voz, fuera de alcance.
- R9: La música por el altavoz no entra en la referencia de la cancelación de eco de la voz, porque sale por otra fábrica; con micrófono abierto y altavoz puede volver a los demás. Mitigación de la épica: aviso de audífonos y bajada al 25 % (C4).
- R12: `getPlayoutData` debe llamarse siempre desde el mismo hilo hasta un `notifyAudioOutputInterrupted`; tras reiniciar el motor el hilo cambia, por eso se avisa antes de volver a arrancar.

## Cierre

### Resumen

iOS recibe el audio compartido por el canal `frecu/share_audio` con una segunda `RTCPeerConnectionFactory` nativa de solo recepción (`ShareAudioReceiver.swift`). Su `RTCAudioDevice` (`StereoPlayoutDevice`) declara 48 kHz y dos canales, pide los tramos a WebRTC con `getPlayoutData` y los reproduce con un `AVAudioSourceNode` en un `AVAudioEngine` propio, sin grabar ni tocar la sesión de la voz. `AppDelegate` lo instala con el registrador `FrecuShareAudio` y el archivo entra en el proyecto de Xcode. Compila con `flutter build ios --simulator --debug`; `docs/audio.md` lo documenta.

### Desviaciones

- Ninguna respecto a esta spec. Respecto al diseño de la épica, el método de recepción se llama `createAnswer` (no `receiveOffer`), como fija el contrato del canal acordado con C3 y C4.

### Decisiones

- Se usa `AVAudioSourceNode` (tira de WebRTC al ritmo del motor) en vez de `AVAudioPlayerNode`, para no programar búferes ni acumular latencia.
- El volumen es el `volume` del nodo fuente; la entrada en 1 s y la bajada al 25 % las hace Dart (C4) con `setVolume`.
- La reproducción la arranca y la detiene el propio módulo de WebRTC (al haber o no enlaces de recepción); `closePeer` solo cierra el enlace.
- Los `addIce` que llegan antes de la oferta remota se guardan por enlace y se aplican al ponerla.

### Pendientes

- Oír en un iPhone real el audio compartido desde el Samsung: estéreo con una prueba de canales izquierdo y derecho distintos, por altavoz, cable y Bluetooth; que la voz no cambie y que el volumen solo mueva el audio compartido (AC10, AC11, AC18, AC19, AC20).
- Comprobar si la unidad VPIO de la voz baja el audio compartido (R6); si es así, configurar su `OtherAudioDuckingConfiguration` sería otro cambio.
- En Bluetooth (HFP) y por el auricular suena en mono (R11); el estéreo por Bluetooth exigiría A2DP y cambiar la sesión de la voz.
