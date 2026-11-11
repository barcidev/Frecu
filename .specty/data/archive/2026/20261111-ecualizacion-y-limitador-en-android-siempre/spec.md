---
kind: standard
epic: 20261111-ecualizar-la-voz-antes-de-enviarla
slice: C2
---

# Ecualización y limitador en Android, siempre enganchados desde Dart (`VoiceEq.kt` con el `Biquad` compartido, `WindFilter.kt` como cadena con el viento opcional, `room_wind_filter.dart`, `wind_filter_datasource.dart`, prueba de AC3 en `room_session_test.dart` y `docs/audio.md`)

## Objetivo

En Android, la voz que sale del micrófono pasa siempre, después del procesado de WebRTC, por una ecualización suave (menos caja a 300 Hz, más presencia a 3 kHz) y un limitador que evita que el realce sature. La frecu engancha esa cadena nativa al arrancar la voz aunque el filtro de viento esté apagado; el interruptor de Ajustes solo enciende o apaga el paso alto del viento.

## Fuera de alcance

- iOS (`ios/Runner/AppDelegate.swift`): lo hace el corte C3 con el mismo contrato de `setEnabled`.
- Opus y el SDP (`opus_sdp.dart`, `peer_connection_datasource.dart`, `docs/protocolo.md`): corte C1.
- Interruptor, ajustes o UI nueva para la ecualización; procesar la voz que se recibe.
- Cambiar el corte o el orden del paso alto del viento (150 Hz, Butterworth de 4.º orden).
- Medir la curva en teléfonos reales (queda como prueba manual de AC4).

## Supuestos

- A1: Las muestras de `capturePostProcessing` vienen en coma flotante a escala de 16 bits (±32768), como en el adaptador de iOS; el umbral y el techo del limitador se calculan en esa escala.
  - impacto: alto
- A2: Cada tramo es de 10 ms de voz ya procesada por WebRTC, así que la frecuencia de muestreo sale del largo del tramo, como hoy en el filtro de viento.
- A3: Cuando la voz se reinicia, el plugin puede crear otro `audioProcessingController`: `setEnabled` vuelve a enganchar la cadena si el controlador cambió, y Dart lo vuelve a llamar en cada arranque de la voz.
- A4: Mientras las preferencias no han cargado, la frecu no llama todavía a `setEnabled`, para no encender el viento un instante si está apagado; si fallan al cargar, se usa el valor por defecto (encendido).

## Criterios de aceptación

- AC3: CUANDO arranca la voz en una frecu ENTONCES la cadena nativa del micrófono se engancha aunque el filtro de viento esté apagado en Ajustes (se llama `setEnabled(false)`), y apagar el viento solo quita el paso alto, no la ecualización.
- AC4: CUANDO se habla en Android ENTONCES, después del procesado de WebRTC, la voz pasa por un corte de −2,5 dB a 300 Hz (Q 1), un realce de +3,5 dB a 3 kHz (Q 0,9) y un limitador suave (umbral −3 dBFS, techo −0,3 dBFS, ataque 1 ms, liberación 80 ms) que no recorta en duro.
  - test: manual

## Diseño

- **`VoiceEq.kt`.** `internal class Biquad` (forma directa I del recetario de RBJ) con `highPass(cutoff, sampleRate, q)` y `peaking(freq, sampleRate, q, gainDb)`, sacado de `WindFilter.kt`. `internal class VoiceEq(sampleRate)` con dos campanas (300 Hz, −2,5 dB, Q 1; 3 kHz, +3,5 dB, Q 0,9) y el limitador: envolvente de pico (ataque 1 ms, liberación 80 ms, coeficientes `exp(-1/(t·fs))`), ganancia `umbral / envolvente` por encima del umbral (−3 dBFS = 32768·10^(−3/20)), y lo que aún pase el umbral se dobla con `umbral + (techo − umbral)·tanh((|y| − umbral)/(techo − umbral))`, con el signo de la muestra, así que nunca pasa del techo (−0,3 dBFS) ni recorta en duro.
- **`WindFilter.kt` como cadena.** El mismo objeto `ExternalAudioFrameProcessing` procesa en orden: paso alto del viento (solo si `windOn`) → `VoiceEq`. `setEnabled(on)` necesita el plugin y su `capturePostProcessing`; si la cadena no está enganchada a ese `capturePostProcessing` (o el plugin creó otro), la añade; luego fija `windOn = on` y devuelve `true`. Al apagar el viento solo deja de pasar por el paso alto (y se reinician sus estados al volver a encenderlo); la cadena no se quita.
- **`RoomWindFilter`.** Sigue `(preferencia cargada?, voz arrancada)`. Con la voz arrancada llama a `setEnabled(<preferencia>)` hasta que el lado nativo acepte (reintentando cada 2 s como hoy), también con la preferencia apagada, y después solo cuando la preferencia cambia. Cuando la voz deja de estar arrancada o al salir, apaga el viento si estaba encendido y olvida el enganche, para que el próximo arranque vuelva a llamar.
- **`WindFilterDataSource`.** Mismo canal y misma firma; cambia la documentación: `setEnabled` engancha la cadena y enciende o apaga solo el viento.

## Archivos

- crear android/app/src/main/kotlin/com/frecu/frecu/VoiceEq.kt — `Biquad` compartido (paso alto y campana) y `VoiceEq` (dos campanas y limitador suave).
- modificar android/app/src/main/kotlin/com/frecu/frecu/WindFilter.kt — pasa a ser la cadena del micrófono: viento opcional → `VoiceEq`, siempre enganchada con `setEnabled`.
- modificar lib/features/room/presentation/pages/room_wind_filter.dart — engancha la cadena al arrancar la voz también con el viento apagado y solo apaga el viento al salir.
- modificar lib/features/room/data/datasources/wind_filter_datasource.dart — documenta el nuevo contrato de `setEnabled`.
- modificar test/features/room/presentation/room_session_test.dart — prueba de AC3: con el viento apagado en Ajustes se llama `setEnabled(false)` al arrancar la voz.
- modificar docs/audio.md — describe la cadena del micrófono (viento opcional, ecualización y limitador).

## Tareas

- [x] T1: Cadena nativa de Android con ecualización y limitador
  - files: android/app/src/main/kotlin/com/frecu/frecu/VoiceEq.kt, android/app/src/main/kotlin/com/frecu/frecu/WindFilter.kt
  - ac: AC4
  - verify: flutter build apk --debug
- [x] T2: La frecu engancha la cadena siempre y el viento es opcional
  - files: lib/features/room/presentation/pages/room_wind_filter.dart, lib/features/room/data/datasources/wind_filter_datasource.dart, test/features/room/presentation/room_session_test.dart
  - ac: AC3
  - verify: flutter test test/features/room/presentation/room_session_test.dart test/features/room/data/wind_filter_datasource_test.dart
- [x] T3: Documentar la cadena del micrófono
  - files: docs/audio.md
  - ac: AC3, AC4
  - verify: flutter analyze

## Riesgos

- R1: Con la escala equivocada el limitador aplastaría la voz — se basa en A1; con escala ±1 simplemente no actuaría.
- R2: Un realce demasiado marcado suena metálico — ≤ 3,5 dB y sin ganancia de compensación; se ajusta tras oírlo en teléfonos reales.
- R3: `room_session_test.dart` usa el puerto 47800 en otras pruebas del repo — si falla por un simulador con una frecu abierta, no es este cambio.

## Cierre

### Resumen

En Android la voz del micrófono pasa siempre, tras el procesado de WebRTC, por la cadena viento opcional → `VoiceEq` (campanas de −2,5 dB a 300 Hz y +3,5 dB a 3 kHz y limitador suave con `tanh`, en escala de 16 bits). `RoomWindFilter` engancha la cadena al arrancar la voz con `setEnabled(<preferencia>)` también con el viento apagado, y al salir solo apaga el viento. El APK de depuración compila; las pruebas de la frecu y del canal pasan, con la de AC3.

### Desviaciones

- `RoomWindFilter` espera a que carguen los Ajustes antes de la primera llamada (supuesto A4), para no encender el viento un instante si está apagado; si fallan al cargar, el viento va encendido.
- `Biquad` deja pasar la señal si la frecuencia no cabe bajo Nyquist, para no inestabilizarse con muestreos bajos.

### Decisiones

- El enganche se recuerda con una referencia débil al `capturePostProcessing`: si el plugin crea otro, `setEnabled` vuelve a añadir la cadena.
- Al encender el viento de nuevo se reinician los estados de su paso alto.

### Pendientes

- Oír la curva y el limitador en teléfonos Android reales (AC4, prueba manual).
- `room_session_test.dart` supera las 1000 líneas de código; dividirlo por responsabilidades queda fuera de este corte.
