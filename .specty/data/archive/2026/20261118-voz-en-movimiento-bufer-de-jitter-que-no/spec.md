---
kind: epic
---

# Voz en movimiento: búfer de jitter que no acumula retraso, filtro de viento más fuerte y registro del micrófono real

## Objetivo

Tras la prueba en moto del 2026-11-17: la voz no arrastra medio segundo de retraso después de un corte de LTE (búfer de jitter acotado a 1 s y que se vacía rápido), el filtro de viento corta más grave (250 Hz en vez de 150 Hz) y el registro de diagnóstico dice qué micrófono y qué salida se usan de verdad y mide el ocultamiento sin contar los silencios por DTX.

## Fuera de alcance

- El audio compartido: usa su propia `RTCPeerConnectionFactory` nativa y conserva su búfer (necesita colchón para música).
- PTT por defecto en movimiento, avisos de usar otro micrófono o cambiar el texto del ajuste del viento: el subtítulo («quita el retumbo del viento y del motor») sigue siendo cierto.
- Supresión de viento adaptativa o por espectro: solo se sube la frecuencia del paso alto.
- Elegir otro micrófono que el de la ruta (los audífonos siguen primero en `earpiece`).
- Desplegar el Worker o la web, e instalar en teléfonos.

## Supuestos

- A1: flutter_webrtc 1.6.3 lee `audioJitterBufferMaxPackets` y `audioJitterBufferFastAccelerate` del mapa de configuración en Android (`MethodCallHandlerImpl.java`, ~l.1540 y ~l.1563) y en iOS (`FlutterWebRTCPlugin.m`, ~l.2346 y ~l.2367). Comprobado en el código del paquete.
  - impacto: alto
- A2: Con tramas Opus de 20 ms, 50 paquetes son 1 s de búfer como máximo: sobra para el jitter medido (rtt 110–170 ms) y corta la cola de ~590 ms que dejó un corte de LTE; `fastAccelerate` deja a NetEq quitar varias tramas seguidas al bajar.
  - impacto: alto
- A3: La inteligibilidad de la voz está entre 300 Hz y 3,4 kHz (banda telefónica); un Butterworth de 4.º orden a 250 Hz quita ~0,9 dB a 300 Hz, ~8 dB a 200 Hz, ~18 dB a 150 Hz y ~32 dB a 100 Hz, donde está casi toda la energía del viento y del motor. La fundamental de una voz grave baja, pero el tono se sigue oyendo por sus armónicos.
  - impacto: alto
- A4: `silentConcealedSamples` existe en `inbound-rtp` de libwebrtc (app) y de los navegadores (web); si falta, se toma como 0 y la métrica queda como antes.
- A5: Los nombres de los Bluetooth pueden ser personales («AirPods de …»): de ellos solo se registra el tipo. De los demás (cable, USB, integrados) se registra tipo y nombre.
- A6: En Android, `AudioManager.activeRecordingConfigurations` devuelve las grabaciones de la propia app con su `audioDevice` (API 24+), que es el micrófono que se usa de verdad; `communicationDevice` (API 31+) es el dispositivo de comunicación fijado.

## Criterios de aceptación

- AC1: CUANDO se crea un enlace de voz ENTONCES su configuración lleva `audioJitterBufferMaxPackets: 50` y `audioJitterBufferFastAccelerate: true`, además de lo de antes (`iceServers`, `sdpSemantics`, `iceTransportPolicy` si se fuerza el relevo).
- AC2: CUANDO el registro lee la entrada de un enlace ENTONCES `rxConc%` es el porcentaje de muestras ocultadas sin contar las silenciosas (`(concealed − silentConcealed) / (total − silentConcealed)`), `rxConcAll%` el de antes y `rxSil` el contador de silenciosas; con PTT suelto (todo silencio por DTX) `rxConc%` no da 100.
- AC3: CUANDO el invitado web registra la entrada de un enlace ENTONCES `in.concealedPct` cuenta solo el ocultamiento no silencioso, `in.concealedAllPct` el de antes e `in.silentConcealed` el contador de silenciosas.
- AC4: CUANDO el filtro de viento está encendido ENTONCES el paso alto es un Butterworth de 4.º orden a 250 Hz, igual en Android (`WindFilter.kt`) y en iOS (`AppDelegate.swift`), y docs/audio.md lo dice.
  - test: manual
- AC5: CUANDO se piden los dispositivos de audio por `frecu/audio_route` (`devices`) ENTONCES Android responde `in` (el micrófono de la grabación activa) y `out` (el dispositivo de comunicación) e iOS `in` y `out` de `currentRoute`, cada uno como `tipo` o `tipo:nombre` unidos con `+` y sin el nombre de los Bluetooth; Dart los entrega como `micDev` y `outDev`, y si el canal falla, vacío.
- AC6: CUANDO hay una frecu activa ENTONCES cada muestra lleva `micDev` y `outDev`, y cuando cambian (al cambiar la ruta se leen 1 s después) se escribe `event audio_devices`.
- AC7: CUANDO alguien lee «Registro de diagnóstico» de docs/plataforma.md y el README de cloud ENTONCES encuentra `micDev`, `outDev`, `audio_devices`, `rxConc%` sin silencios, `rxConcAll%`, `rxSil` y los campos nuevos de la web.
  - test: manual

## Diseño

- `voicePeerConfiguration({iceServers, forceRelay})`, función pública en `peer_connection_datasource.dart` con la constante `voiceJitterBufferMaxPackets = 50`: la usa `_config` y se prueba sin mocks.
- Ocultamiento: `linkDiagnosticsOf` suma `silentConcealedSamples` en `rxSil` y calcula `rxConc%` y `rxConcAll%`. En la web, `inboundSummary` hace lo mismo.
- Dispositivos: método `devices` en `frecu/audio_route` (Android en `FrecuAudioRoute.kt`; iOS, un `FrecuAudioRoute` nuevo en `AppDelegate.swift` que solo responde `devices`). `AudioSessionDataSource.readActiveDevices()` lo lee (inyectable). Interfaz opcional de dominio `AudioDeviceDiagnostics` (`audioDeviceFields`), que implementa `VoiceRepositoryImpl`. El muestreador la lee en cada lectura y 1 s después de cada `audio_route`, y escribe `audio_devices` si cambió.

## Cortes

- C1: Búfer de jitter acotado y ocultamiento sin DTX en la app (`voicePeerConfiguration` en `peer_connection_datasource.dart` con su prueba `voice_peer_configuration_test.dart`; `rxConc%`, `rxConcAll%` y `rxSil` en `peer_connection_diagnostics.dart` con `link_diagnostics_test.dart`; `docs/plataforma.md`)
  - ac: AC1, AC2, AC7
- C2: Ocultamiento sin DTX en el invitado web (`cloud/guest/diag.ts`, `cloud/test/diag.test.ts`, `cloud/README.md`)
  - ac: AC3, AC7
- C3: Nativo: filtro de viento a 250 Hz y método `devices` de `frecu/audio_route` (`WindFilter.kt`, `FrecuAudioRoute.kt`, `ios/Runner/AppDelegate.swift`, comentario de `wind_filter_datasource.dart`, `docs/audio.md`)
  - ac: AC4, AC5
- C4: Registro del micrófono y la salida reales en Dart, depende de C1 y C3 (`readActiveDevices` en `audio_session_datasource.dart` con su prueba; `AudioDeviceDiagnostics` en `room_diagnostics.dart`; `voice_repository_impl.dart`; `micDev`, `outDev` y `audio_devices` en `diagnostic_sampler_provider.dart`; `docs/plataforma.md`)
  - ac: AC5, AC6, AC7
  - depends: C1, C3

## Riesgos

- R1: Un búfer de 1 s podría cortar audio con jitter extremo (más de 1 s) — NetEq ocultaría en vez de retrasar; el registro (`rxJbMs`, `rxConc%`, `rxCev`) lo mostrará en la próxima prueba.
- R2: 250 Hz adelgaza las voces graves — sigue siendo opcional (Ajustes › Voz) y la caída a 300 Hz es <1 dB; se oirá en la prueba en moto.
- R3: `AppDelegate.swift` está cerca del límite de líneas — el canal iOS se escribe compacto.

## Cierre

### Resumen

Tras la prueba en moto del 2026-11-17: los enlaces de voz acotan el búfer de jitter a 50 paquetes (1 s) con `fastAccelerate` (C1); el registro mide el ocultamiento sin los silencios por DTX en la app (`rxConc%`, `rxConcAll%`, `rxSil`, C1) y en el invitado web (`in.concealedPct`, `in.concealedAllPct`, `in.silentConcealed`, C2); el filtro de viento corta a 250 Hz en Android e iOS y `frecu/audio_route` responde `devices` (C3); y el registro escribe `micDev`, `outDev` y `audio_devices` (C4). Compilan el APK debug y la app de iOS para simulador.

### Desviaciones

- Se partió en épica de cuatro cortes por tamaño.
- `voicePeerConfiguration` vive en `voice_peer_configuration.dart` (límite de 500 líneas).
- El comentario de `wind_filter_datasource.dart` pasó de C3 a C4.

### Decisiones

- 250 Hz y no más: la caída a 300 Hz es menor de 1 dB.
- De los Bluetooth solo se registra el tipo.
- El texto del ajuste del viento no cambia.

### Pendientes

- Probar en el Samsung con los audífonos USB-C y en moto: que `micDev` dice el micrófono de los audífonos, que el viento baja con 250 Hz sin dañar voces graves y que `rxJbMs` vuelve pronto tras un corte de LTE.
