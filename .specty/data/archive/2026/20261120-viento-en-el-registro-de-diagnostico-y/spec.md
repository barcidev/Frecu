---
kind: standard
epic: 20261120-supresor-de-viento-que-distingue-la-voz-del
slice: C3
---

# Viento en el registro de diagnóstico y documentación (`stats` en `wind_filter_datasource.dart` con su prueba, campos `wind` y `windAttDb` en `diagnostic_sampler_provider.dart`, y `docs/audio.md`)

## Objetivo

Que el registro `frecu-diagnostico.log` diga cuánto tiempo hubo viento y cuánto lo bajó el supresor, para medirlo en el teléfono, y que `docs/audio.md` explique el supresor nuevo.

## Fuera de alcance

- El algoritmo nativo (C1 en Android, C2 en iOS); aquí solo se lee su `stats`.
- Interfaz o textos visibles nuevos.

## Supuestos

- A1: El canal `frecu/wind_filter` responde a `stats` con `frames`, `windFrames`, `inEnergy` y `outEnergy` y los pone a cero (Android ya; iOS en C2). Sin respuesta o con error, no hay campos.

## Criterios de aceptación

- AC1: CUANDO `stats` devuelve tramos ENTONCES `WindFilterDataSource.stats()` da `wind` (porcentaje entero de tramos con viento) y, si hubo viento y salida, `windAttDb` (10·log10 de entrada/salida, un decimal); CUANDO no hay tramos (filtro apagado), falla el canal o no hay parte nativa ENTONCES devuelve un mapa vacío.
- AC2: CUANDO el registro de diagnóstico está activo en una frecu ENTONCES cada muestra lleva los campos de `stats()` leídos en esa lectura, como `micDev` y `outDev`.
- AC3: CUANDO se lee `docs/audio.md` ENTONCES explica el supresor (rasgos, umbrales, atenuaciones) y los campos `wind` y `windAttDb`.
  - test: manual

## Archivos

- modificar lib/features/room/data/datasources/wind_filter_datasource.dart — leer y convertir `stats`
- modificar test/features/room/data/wind_filter_datasource_test.dart — pruebas de `stats`
- modificar lib/features/room/presentation/providers/diagnostic_sampler_provider.dart — añadir `wind` y `windAttDb` a la muestra
- modificar docs/audio.md — documentar el supresor y los campos

## Tareas

- [x] T1: `stats()` en la fuente del filtro de viento
  - files: lib/features/room/data/datasources/wind_filter_datasource.dart, test/features/room/data/wind_filter_datasource_test.dart
  - ac: AC1
  - verify: flutter test test/features/room/data/wind_filter_datasource_test.dart
- [x] T2: Campos del viento en la muestra del diagnóstico y documentación
  - files: lib/features/room/presentation/providers/diagnostic_sampler_provider.dart, docs/audio.md
  - ac: AC2, AC3
  - verify: flutter test test/features/room/presentation/diagnostic_sampler_test.dart

## Cierre

### Resumen

`WindFilterDataSource.stats()` convierte la estadística nativa en `wind` (porcentaje de tramos con viento) y `windAttDb`; `DiagnosticSampler` la lee en cada lectura y la añade a la muestra. `docs/audio.md` explica el supresor, sus umbrales, atenuaciones y los campos.

### Desviaciones

- Se añadió al alcance `diagnostic_sampler_test.dart` para la prueba de AC2.

### Decisiones

- La conversión vive en Dart (probable) y lo nativo solo cuenta; la lectura pone a cero los contadores, así que cada muestra cubre el intervalo desde la anterior (2 o 10 s).

### Pendientes

- iOS responde a `stats` cuando cierre C2; hasta entonces en iPhone no aparecen los campos.
