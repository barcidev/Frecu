---
kind: epic
---

# Ecualizar la voz antes de enviarla

## Objetivo

La voz que sale de cada teléfono se ecualiza siempre antes de enviarse, para que se escuche clara: menos sonido de caja en los graves medios, más presencia en las consonantes y un limitador suave para que el realce no sature. Además, Opus pide banda completa a ~48 kbps. Decidido por el usuario: siempre activa, sin interruptor en Ajustes.

## Fuera de alcance

- Interruptor, ajustes o cualquier UI nueva para la ecualización.
- Procesar la voz que se recibe (`renderPreProcessing`): solo se toca lo que sale del micrófono.
- Cambiar las restricciones de `getUserMedia` (eco, ruido y ganancia siguen en `true`) o el filtro de viento, que sigue con su interruptor.
- Ajustar la curva por modelo de teléfono o medirla en el campo (queda como prueba en teléfonos reales).
- Otros parámetros de Opus (DTX, `ptime`, estéreo real).

## Supuestos

- A1: Las muestras de los ganchos de captura de flutter_webrtc vienen en coma flotante a escala de 16 bits (±32768), no en ±1: el adaptador de iOS las copia tal cual a `int16`.
  - impacto: alto
- A2: La cadena ve la voz ya procesada por WebRTC (eco, ruido y ganancia), en tramos de 10 ms, como el filtro de viento, así que la frecuencia de muestreo sale del largo del tramo.
- A3: libwebrtc acepta cambiar el `a=fmtp` de Opus de la descripción local antes de `setLocalDescription`, y cada lado codifica según el fmtp de la descripción del otro: si los dos piden 48 kbps en la suya, las dos direcciones van a 48 kbps.
  - impacto: alto
- A4: En la malla de hasta 6 personas, 48 kbps por enlace (≈ 240 kbps de subida) cabe en la red local y en el modo internet con TURN.

## Criterios de aceptación

- AC1: CUANDO se crea una oferta o una respuesta con Opus ENTONCES la descripción local y la que se envía llevan en el `a=fmtp` de Opus `maxaveragebitrate=48000`, `maxplaybackrate=48000`, `useinbandfec=1` y `stereo=0`, conservan los demás parámetros y no cambian otros códecs ni los saltos de línea.
- AC2: CUANDO el SDP trae Opus sin línea `a=fmtp` ENTONCES se añade una tras su `a=rtpmap`; CUANDO no trae Opus ENTONCES queda igual; aplicarlo dos veces da lo mismo que una.
- AC3: CUANDO arranca la voz en una frecu ENTONCES la cadena nativa del micrófono se engancha aunque el filtro de viento esté apagado en Ajustes (se llama `setEnabled(false)`), y apagar el viento solo quita el paso alto, no la ecualización.
- AC4: CUANDO se habla en Android o en iOS ENTONCES, después del procesado de WebRTC, la voz pasa por un corte de −2,5 dB a 300 Hz (Q 1), un realce de +3,5 dB a 3 kHz (Q 0,9) y un limitador suave (umbral −3 dBFS, techo −0,3 dBFS, ataque 1 ms, liberación 80 ms) que no recorta en duro.
  - test: manual

## Diseño

- **SDP (pura y testeable).** `lib/features/room/data/datasources/opus_sdp.dart`: `String tuneOpus(String sdp)` busca los `a=rtpmap:<pt> opus/48000…`, fusiona en su `a=fmtp:<pt>` los parámetros de `opusVoiceParams` (los existentes se sobrescriben y los demás se conservan en su orden) o añade la línea si falta, y respeta el salto de línea del SDP (`\r\n` o `\n`). `PeerConnectionDataSource` la aplica a la oferta y a la respuesta antes de `setLocalDescription` y envía esa misma.
- **Cadena nativa.** El procesador que ya existe en `capturePostProcessing` (Android) y `capturePostProcessingAdapter` (iOS) pasa a ser la cadena del micrófono, en un solo procesador para fijar el orden: paso alto del viento (solo si está encendido) → `VoiceEq` (dos campanas RBJ y limitador). `setEnabled(on)` por `frecu/wind_filter` engancha la cadena si aún no lo está (en Android, de nuevo si el plugin creó otro `audioProcessingController`) y enciende o apaga solo el paso alto; ya no la quita. La cadena se queda enganchada al salir: sin frecu no hay captura.
- **Android.** `VoiceEq.kt` con `VoiceEq` y el `Biquad` compartido (paso alto y campana), sacado de `WindFilter.kt`.
- **iOS.** En `AppDelegate.swift`, `VoiceEq` y el `Biquad` (con campana) pasan a ser tipos `fileprivate` junto a `WindFilter`.
- **Dart.** `RoomWindFilter` llama a `setEnabled(<preferencia>)` en cuanto arranca la voz, también con la preferencia apagada (reintentando cada 2 s como hoy), y al salir apaga el viento si estaba encendido.
- **Limitador.** Envolvente de pico con ataque de 1 ms y liberación de 80 ms; ganancia `umbral / envolvente` por encima del umbral; lo que aún pase el umbral antes de que la ganancia baje se dobla con `tanh` hacia el techo, sin recorte duro.

## Cortes

- C1: Opus a 48 kbps banda completa en la oferta y la respuesta (`opus_sdp.dart` con `tuneOpus`, sus pruebas, aplicado en `peer_connection_datasource.dart`, y `docs/protocolo.md`)
  - ac: AC1, AC2
- C2: Ecualización y limitador en Android, siempre enganchados desde Dart (`VoiceEq.kt` con el `Biquad` compartido, `WindFilter.kt` como cadena con el viento opcional, `room_wind_filter.dart`, `wind_filter_datasource.dart`, prueba de AC3 en `room_session_test.dart` y `docs/audio.md`)
  - ac: AC3, AC4
- C3: Ecualización y limitador en iOS (`VoiceEq` y `Biquad` con campana en `ios/Runner/AppDelegate.swift`, cadena siempre enganchada con el viento opcional)
  - ac: AC4

## Riesgos

- R1: Una curva demasiado marcada suena metálica — realces moderados (≤ 3,5 dB) y sin ganancia de compensación; se ajusta tras oírla en teléfonos reales.
- R2: El limitador con la escala equivocada aplastaría la voz — se basa en A1 (escala de 16 bits, verificada en el adaptador de iOS); con escala ±1 simplemente no actuaría.
- R3: Un SDP reescrito mal haría fallar la negociación — función pura con pruebas, solo toca líneas de Opus, e idempotente.
- R5: C2 y C3 van en paralelo — no comparten archivos: C2 toca Android, Dart y docs; C3 solo `AppDelegate.swift`, y respeta el mismo contrato de `setEnabled` descrito en Diseño.
- R4: La prueba de AC3 vive en `room_session_test.dart`, que usa el puerto 47800 en otras pruebas del repo — si falla por un simulador con una frecu abierta, no es este cambio.
