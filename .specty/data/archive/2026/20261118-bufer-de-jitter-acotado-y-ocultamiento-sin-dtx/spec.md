---
kind: standard
epic: 20261118-voz-en-movimiento-bufer-de-jitter-que-no
slice: C1
---

# Búfer de jitter acotado y ocultamiento sin DTX en la app

## Objetivo

Los enlaces de voz acotan el búfer de jitter a 1 s y lo vacían rápido, para que un corte de LTE no deje medio segundo de retraso durante minutos (P420). El registro de diagnóstico mide el ocultamiento sin contar los silencios por DTX (P422).

## Fuera de alcance

- El audio compartido (fábrica nativa aparte, con su propio búfer).
- El invitado web (corte C2) y el registro de dispositivos (corte C4).

## Supuestos

- A1: flutter_webrtc 1.6.3 lee `audioJitterBufferMaxPackets` y `audioJitterBufferFastAccelerate` del mapa de configuración en Android (`MethodCallHandlerImpl.java` ~l.1540 y ~l.1563) y en iOS (`FlutterWebRTCPlugin.m` ~l.2346 y ~l.2367). Comprobado en el código del paquete.
  - impacto: alto
- A2: Con tramas Opus de 20 ms, 50 paquetes son 1 s como máximo (el por defecto, 200, son 4 s): sobra para el jitter medido (rtt 110–170 ms) y corta la cola de ~590 ms tras un corte. `fastAccelerate` deja a NetEq quitar varias tramas seguidas al bajar el retardo.
  - impacto: alto
- A3: `silentConcealedSamples` existe en `inbound-rtp` de libwebrtc; si falta se toma como 0.

## Criterios de aceptación

- AC1: CUANDO se crea un enlace de voz ENTONCES su configuración lleva `audioJitterBufferMaxPackets: 50` y `audioJitterBufferFastAccelerate: true`, además de `iceServers`, `sdpSemantics` y `iceTransportPolicy: relay` si se fuerza el relevo.
- AC2: CUANDO el registro lee la entrada de un enlace ENTONCES `rxConc%` es `(concealed − silentConcealed) / (total − silentConcealed) × 100`, `rxConcAll%` el porcentaje con silencios (el de antes) y `rxSil` el contador de muestras ocultadas silenciosas; con todo el ocultamiento silencioso (PTT suelto) `rxConc%` es 0.
- AC3: CUANDO alguien lee «Registro de diagnóstico» de docs/plataforma.md ENTONCES encuentra `rxConc%` sin silencios, `rxConcAll%` y `rxSil`.
  - test: manual

## Archivos

- modificar lib/features/room/data/datasources/peer_connection_datasource.dart — `voicePeerConfiguration` con el búfer de jitter
- crear test/features/room/data/voice_peer_configuration_test.dart — prueba de la configuración
- modificar lib/features/room/data/datasources/peer_connection_diagnostics.dart — ocultamiento sin silencios
- modificar test/features/room/data/link_diagnostics_test.dart — prueba del ocultamiento
- modificar docs/plataforma.md — campos nuevos

## Tareas

- [x] T1: Búfer de jitter acotado en los enlaces de voz
  - files: lib/features/room/data/datasources/peer_connection_datasource.dart, test/features/room/data/voice_peer_configuration_test.dart
  - ac: AC1
  - verify: flutter test test/features/room/data/voice_peer_configuration_test.dart test/features/room/data/peer_connection_datasource_test.dart
- [x] T2: Ocultamiento sin silencios por DTX en el registro
  - files: lib/features/room/data/datasources/peer_connection_diagnostics.dart, test/features/room/data/link_diagnostics_test.dart, docs/plataforma.md
  - ac: AC2, AC3
  - verify: flutter test test/features/room/data/link_diagnostics_test.dart

## Riesgos

- R1: Con jitter de más de 1 s NetEq ocultaría en vez de retrasar — se verá en `rxJbMs`, `rxConc%` y `rxCev` en la próxima prueba.

## Cierre

### Resumen

Los enlaces de voz se crean con `audioJitterBufferMaxPackets: 50` (1 s con tramas de 20 ms; el por defecto son 200) y `audioJitterBufferFastAccelerate: true`, desde `voicePeerConfiguration`. El registro da `rxConc%` sin los silencios por DTX, `rxConcAll%` con ellos y `rxSil`.

### Desviaciones

- `voicePeerConfiguration` vive en un archivo nuevo, `voice_peer_configuration.dart` (S1), para no pasar de 500 líneas en `peer_connection_datasource.dart`.

### Decisiones

- Con todo el ocultamiento silencioso (`rxTot − rxSil` = 0) `rxConc%` es 0; `rxSil` se acota a `rxConc`.

### Pendientes

- Probar en moto con cortes de LTE que `rxJbMs` vuelve pronto a ~70–100 ms y que `rxConc%`/`rxCev` no suben.
