---
kind: standard
epic: 20261111-ecualizar-la-voz-antes-de-enviarla
slice: C3
---

# Ecualización y limitador en iOS (`VoiceEq` y `Biquad` con campana en `ios/Runner/AppDelegate.swift`, cadena siempre enganchada con el viento opcional)

## Objetivo

En iOS, la voz que sale del micrófono pasa siempre, después del procesado de WebRTC, por una ecualización (menos caja en 300 Hz, más presencia en 3 kHz) y un limitador suave, para que se escuche clara sin saturar. El filtro de viento sigue siendo opcional dentro de la misma cadena.

## Fuera de alcance

- Android, Dart, SDP de Opus y documentación (cortes C1 y C2 de la épica).
- Procesar la voz que se recibe (`renderPreProcessingAdapter`).
- Interruptor o UI para la ecualización.
- Ajustar la curva por modelo de teléfono.

## Supuestos

- A1: Las muestras de `RTCAudioBuffer` en `capturePostProcessingAdapter` vienen en coma flotante a escala de 16 bits (±32768): el adaptador de flutter_webrtc 1.6.3 las copia tal cual a `int16`.
  - impacto: alto
- A2: La cadena recibe tramos de 10 ms ya procesados por WebRTC, así que la frecuencia de muestreo sale del largo del tramo, como hoy en `WindFilter`.
- A3: El lado Dart (C2) llama `setEnabled(false)` al arrancar la voz aunque el viento esté apagado; iOS debe enganchar la cadena también en ese caso.
  - impacto: alto

## Criterios de aceptación

- AC4: CUANDO se habla en iOS ENTONCES, después del procesado de WebRTC, la voz pasa por el paso alto del viento (solo si está encendido), un corte de −2,5 dB a 300 Hz (Q 1), un realce de +3,5 dB a 3 kHz (Q 0,9) y un limitador suave (umbral −3 dBFS, techo −0,3 dBFS, ataque 1 ms, liberación 80 ms) que no recorta en duro; `setEnabled` por `frecu/wind_filter` engancha la cadena si no lo está y solo enciende o apaga el paso alto.
  - test: manual

## Diseño

- `WindFilter` sigue siendo el único `ExternalAudioProcessingDelegate` en `capturePostProcessingAdapter` y pasa a ser la cadena del micrófono: paso alto (si `enabled`) → `VoiceEq`.
- `setEnabled(on)`: si la cadena no está enganchada, `addProcessing(self)` una vez; luego solo cambia `enabled`. Al apagar el paso alto se reinicia su estado para no arrastrar memoria al volver a encenderlo. Nunca llama `removeProcessing`.
- `Biquad` pasa a `fileprivate struct` de nivel superior, con `highPass` y `peaking` (campana RBJ: `A = 10^(dB/40)`, `alpha = sin(w0)/(2Q)`).
- `VoiceEq` (`fileprivate struct`): dos campanas y el limitador. Escala de 16 bits: umbral `32768·10^(−3/20)`, techo `32768·10^(−0,3/20)`. Envolvente de pico con coeficientes de ataque `exp(−1/(0,001·fs))` y liberación `exp(−1/(0,080·fs))`; ganancia `umbral/envolvente` por encima del umbral; lo que tras la ganancia pase el umbral se dobla con `tanh` hacia el techo: `umbral + (techo − umbral)·tanh((|y| − umbral)/(techo − umbral))`.
- Se reconfiguran filtros y limitador cuando cambia la frecuencia (tramo de 10 ms), bajo el mismo `NSLock`.

## Archivos

- modificar ios/Runner/AppDelegate.swift — `VoiceEq`, `Biquad` con campana y `WindFilter` como cadena siempre enganchada con el viento opcional.

## Tareas

- [ ] T1: Cadena del micrófono en iOS con `VoiceEq`, campana y limitador
  - files: ios/Runner/AppDelegate.swift
  - ac: AC4
  - verify: flutter build ios --simulator --debug --no-codesign

## Riesgos

- R1: Con la escala equivocada el limitador aplastaría la voz — se basa en A1; con escala ±1 simplemente no actuaría.
- R2: Sin `removeProcessing`, la cadena queda enganchada al salir — sin frecu no hay captura, igual que en Android.
