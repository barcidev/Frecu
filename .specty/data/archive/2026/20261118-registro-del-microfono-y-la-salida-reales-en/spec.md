---
kind: standard
epic: 20261118-voz-en-movimiento-bufer-de-jitter-que-no
slice: C4
---

# Registro del micrófono y la salida reales

## Objetivo

El registro de diagnóstico dice qué micrófono y qué salida usa de verdad la voz (P421: en la moto la ruta era `earpiece` y no se sabía si el micrófono era el de los audífonos USB-C), en cada muestra y cuando cambian, leyéndolo de `devices` de `frecu/audio_route` (corte C3).

## Fuera de alcance

- Lo nativo (corte C3) y elegir otro micrófono.
- Pantallas o textos de la app.

## Supuestos

- A1: `devices` responde `{in, out}` con textos o nulos (corte C3); si el canal falla o no existe (pruebas, otra plataforma) no se registra nada.
- A2: Leer el canal cada 2 s mientras hay frecu y el registro está activo (solo debug y profile) no pesa: es una llamada corta en el hilo principal.
- A3: La ruta nueva se fija en el hilo principal detrás de audioswitch, así que se lee 1 s después de cada `audio_route`.

## Criterios de aceptación

- AC1: CUANDO se leen los dispositivos activos ENTONCES `AudioSessionDataSource.readActiveDevices()` devuelve `micDev` (de `in`) y `outDev` (de `out`) sin los nulos o vacíos, y un mapa vacío si el canal falla o responde otra cosa.
- AC2: CUANDO el repositorio de voz es el real ENTONCES implementa `AudioDeviceDiagnostics` y su `audioDeviceFields` son los de `readActiveDevices()`.
- AC3: CUANDO hay una frecu activa con el registro activo ENTONCES cada muestra lleva `micDev` y `outDev`, y cuando cambian (se leen en cada lectura y 1 s después de cada `audio_route`) se escribe `event audio_devices micDev=… outDev=…`.
  - test: manual
- AC4: CUANDO alguien lee «Registro de diagnóstico» de docs/plataforma.md ENTONCES encuentra `micDev`, `outDev` y el evento `audio_devices`, y el comentario de `wind_filter_datasource.dart` dice 250 Hz.
  - test: manual

## Archivos

- modificar lib/features/room/data/datasources/audio_session_datasource.dart — `readActiveDevices`
- modificar test/features/room/data/audio_session_datasource_test.dart — prueba de `readActiveDevices`
- modificar lib/features/room/domain/repositories/room_diagnostics.dart — interfaz `AudioDeviceDiagnostics`
- modificar lib/features/room/data/repositories/voice_repository_impl.dart — implementar `AudioDeviceDiagnostics`
- modificar test/features/room/data/voice_repository_test.dart — prueba de `audioDeviceFields`
- modificar lib/features/room/presentation/providers/diagnostic_sampler_provider.dart — `micDev`, `outDev` y `audio_devices`
- modificar lib/features/room/data/datasources/wind_filter_datasource.dart — comentario del corte (250 Hz)
- modificar docs/plataforma.md — campos nuevos del registro

## Tareas

- [x] T1: Lectura de los dispositivos activos en datos y dominio
  - files: lib/features/room/data/datasources/audio_session_datasource.dart, test/features/room/data/audio_session_datasource_test.dart, lib/features/room/domain/repositories/room_diagnostics.dart, lib/features/room/data/repositories/voice_repository_impl.dart, test/features/room/data/voice_repository_test.dart
  - ac: AC1, AC2
  - verify: flutter test test/features/room/data/audio_session_datasource_test.dart test/features/room/data/voice_repository_test.dart
- [x] T2: Dispositivos en las muestras y en el evento `audio_devices`
  - files: lib/features/room/presentation/providers/diagnostic_sampler_provider.dart, lib/features/room/data/datasources/wind_filter_datasource.dart, docs/plataforma.md
  - ac: AC3, AC4
  - verify: flutter test test/features/room/presentation/diagnostic_sampler_test.dart test/features/room/presentation/room_flow_test.dart

## Cierre

### Resumen

Cada muestra del registro lleva `micDev` y `outDev` (el micrófono y la salida reales, de `devices` de `frecu/audio_route`) y el evento `audio_devices` sale cuando cambian; se leen en cada lectura y 1 s después de cada `audio_route`. `AudioSessionDataSource.readActiveDevices()` y la interfaz de dominio `AudioDeviceDiagnostics` (en `VoiceRepositoryImpl`) los entregan.

### Desviaciones

- Ninguna.

### Decisiones

- Un fallo del canal no corta la muestra: `readActiveDevices` devuelve vacío y el muestreador escribe `devices_error` solo si falla el repositorio.

### Pendientes

- Ninguno
