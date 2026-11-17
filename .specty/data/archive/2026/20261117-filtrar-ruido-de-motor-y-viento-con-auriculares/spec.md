---
kind: quick
---

# Filtrar ruido de motor y viento con auriculares cableados

## Objetivo

Con auriculares de cable en Android (Samsung S26 Ultra), el ruido del motor y del viento se oye al hablar y, en micrófono Abierto, mantiene a la persona «hablando» aunque calle. Dos causas en el código: (1) las restricciones de `getUserMedia` van en claves sueltas (`echoCancellation`, `noiseSuppression`, `autoGainControl`) que flutter_webrtc ignora en Android (solo lee `mandatory`/`optional`), así que WebRTC usa la supresión de ruido del sistema (`NoiseSuppressor`) y apaga la suya; con el micrófono del cable esa supresión apenas actúa. (2) El detector de voz de Abierto (`VoiceActivityDetector`) solo compara el nivel con −36 dBFS fijo, y el ruido constante lo supera.

El arreglo: en Android pedir la supresión de ruido por software de WebRTC (nivel alto, `noiseSuppressionMode: software`, que webrtc-sdk M150 admite por separado del eco en Android) manteniendo la cancelación de eco del sistema (`auto`), y que el detector de Abierto mida el piso de ruido (el mínimo de los últimos ~3 s de niveles) y exija que la voz lo supere por 10 dB además del umbral fijo. iOS no cambia en la captura (VPIO une eco y ruido; pedir software ahí apagaría VPIO). PTT sigue igual: anuncia al pulsar y al soltar.

Comportamiento esperado:

- En Android, `getUserMedia` recibe en `audio.optional`: `googEchoCancellation: true`, `googAutoGainControl: true`, `googNoiseSuppression: true`, `noiseSuppressionMode: software` y `googHighpassFilter: true`, sin `echoCancellationMode` (el eco sigue en automático, del sistema si lo hay). En iOS no se envía `noiseSuppressionMode`.
- El detector conserva el umbral fijo (−36 dBFS) y la retención (400 ms). Mientras no tenga una ventana llena de niveles (~3 s, 30 lecturas de 100 ms; los niveles 0 no cuentan), se comporta como hoy. Con la ventana llena, el umbral es el mayor entre el fijo y el piso de ruido (el mínimo de la ventana) +10 dB.
- Con ruido constante sobre −36 dBFS, la persona deja de verse «hablando» al llenarse la ventana (≈3 s + retención) y una voz 10 dB sobre el ruido la vuelve a encender. En silencio el umbral sigue siendo −36 dBFS. Las pausas entre palabras bajan el piso al instante, así que hablar seguido no lo apaga.
- `reset()` (al silenciar o cambiar de modo) vuelve al silencio pero conserva la ventana, para no tener otra vez 3 s de «hablando» por el ruido al reabrir el micrófono.
- Las ráfagas de viento que superan en 10 dB el piso todavía cuentan como voz (el detector solo ve el nivel); el filtro de viento y la supresión de ruido las atenúan antes.

## Archivos

- modificar lib/features/room/data/datasources/peer_connection_datasource.dart — restricciones de audio por plataforma: en Android en `optional`, con supresión de ruido por software; parámetro `isAndroid` inyectable para probarlo
- modificar lib/features/room/data/repositories/voice_activity_detector.dart — piso de ruido (mínimo de una ventana de ~3 s de niveles) y umbral adaptativo (piso +10 dB, nunca menor que −36 dBFS); `reset()` conserva la ventana
- crear test/features/room/data/voice_noise_test.dart — pruebas de las restricciones de audio en Android e iOS y del detector con ruido constante, voz sobre el ruido, silencio, pausas y `reset()`
- modificar docs/audio.md — procesado de WebRTC en Android (ruido por software, eco del sistema) y el umbral adaptativo del detector de Abierto

## Tareas

- [x] T1: Supresión de ruido por software en Android y detector de voz con piso de ruido
  - files: lib/features/room/data/datasources/peer_connection_datasource.dart, lib/features/room/data/repositories/voice_activity_detector.dart, test/features/room/data/voice_noise_test.dart, docs/audio.md
  - verify: flutter test test/features/room/data/voice_noise_test.dart test/features/room/data/open_mic_voice_test.dart test/features/room/data/peer_connection_datasource_test.dart test/features/room/data/voice_mesh_test.dart && flutter analyze

## Cierre

### Resumen

Android pide la supresión de ruido por software de WebRTC con el eco automático (microphone_constraints.dart); el detector de Abierto suma un piso de ruido (mínimo de 30 lecturas, +10 dB) sin bajar de −36 dBFS; pruebas en voice_noise_test.dart
