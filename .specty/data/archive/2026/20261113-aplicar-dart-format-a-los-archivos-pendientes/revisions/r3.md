---
kind: standard
---

# Aplicar dart format a los archivos pendientes en develop

## Objetivo

Dejar la base de código Dart en `develop` cumpliendo `dart format --output=none --set-exit-if-changed .` sin modificar lógica ni comportamiento, resolviendo las entradas pendientes `P293` y `P297`.

## Fuera de alcance

- Modificar código de producción o pruebas fuera del formato aplicado por `dart format`.
- Formatear archivos fuera de los 10 detectados por `dart format --output=none --set-exit-if-changed lib test`.
- Resolver otras deudas de `specty check --all` (`dart-strict`, `max-lines`, `function-lines`, `complexity`).

## Supuestos

- A1: Ejecutar `dart format` sobre los 10 archivos que fallan `dart format --output=none --set-exit-if-changed lib test` deja `dart format --output=none --set-exit-if-changed .` en cero cambios sin alterar comportamiento ni romper pruebas.

## Criterios de aceptación

- AC1: CUANDO se ejecuta `dart format --output=none --set-exit-if-changed .` en la raíz del proyecto ENTONCES el comando finaliza con código 0 y sin archivos modificados.
- AC2: CUANDO se ejecutan `flutter analyze` y `flutter test` tras formatear ENTONCES ambos finalizan sin errores ni regresiones.
- AC3: CUANDO el formateo y las verificaciones pasan ENTONCES `P293` y `P297` quedan resueltos en la memoria de Specty.

## Archivos

- modificar lib/features/room/data/repositories/voice_repository_impl.dart — aplicar formato estándar de `dart format`
- modificar lib/features/room/presentation/providers/voice_provider.dart — aplicar formato estándar de `dart format`
- modificar test/features/room/data/internet_voice_mesh_test.dart — aplicar formato estándar de `dart format`
- modificar test/features/room/data/opus_negotiation_test.dart — aplicar formato estándar de `dart format`
- modificar test/features/room/data/opus_sdp_test.dart — aplicar formato estándar de `dart format`
- modificar test/features/room/data/room_succession_test.dart — aplicar formato estándar de `dart format`
- modificar test/features/room/data/signaling_term_test.dart — aplicar formato estándar de `dart format`
- modificar test/features/room/data/web_participant_test.dart — aplicar formato estándar de `dart format`
- modificar test/features/room/presentation/leave_internet_ui_test.dart — aplicar formato estándar de `dart format`
- modificar test/features/share_audio/domain/shared_audio_tone_test.dart — aplicar formato estándar de `dart format`

## Tareas

- [x] T1: Formatear archivos de producción en `lib/`
  - files: lib/features/room/data/repositories/voice_repository_impl.dart, lib/features/room/presentation/providers/voice_provider.dart
  - ac: AC1, AC2
  - verify: dart format --output=none --set-exit-if-changed lib && flutter analyze
- [x] T2: Formatear primera mitad de pruebas en `test/features/room/data/`
  - files: test/features/room/data/internet_voice_mesh_test.dart, test/features/room/data/opus_negotiation_test.dart, test/features/room/data/opus_sdp_test.dart, test/features/room/data/room_succession_test.dart
  - ac: AC1, AC2
  - verify: dart format --output=none --set-exit-if-changed test/features/room/data/internet_voice_mesh_test.dart test/features/room/data/opus_negotiation_test.dart test/features/room/data/opus_sdp_test.dart test/features/room/data/room_succession_test.dart
- [x] T3: Formatear pruebas restantes y verificar suite completa
  - files: test/features/room/data/signaling_term_test.dart, test/features/room/data/web_participant_test.dart, test/features/room/presentation/leave_internet_ui_test.dart, test/features/share_audio/domain/shared_audio_tone_test.dart
  - ac: AC1, AC2, AC3
  - verify: dart format --output=none --set-exit-if-changed . && flutter analyze && flutter test

## Cierre

### Resumen

Se aplicó `dart format` a los 10 archivos de Dart desformateados en `develop` (2 en `lib/` y 8 en `test/`), verificando `dart format --output=none --set-exit-if-changed .`, `flutter analyze` y `flutter test` sin errores, y se marcaron como resueltas `P293` y `P297`.

### Desviaciones

- En `develop` eran 10 los archivos desformateados detectados por `dart format --output=none --set-exit-if-changed lib test` (en lugar de 7 u 4 mencionados inicialmente); se formatearon los 10 sin alterar su lógica.

### Decisiones

- Ninguna.

### Pendientes

- Ninguno.
