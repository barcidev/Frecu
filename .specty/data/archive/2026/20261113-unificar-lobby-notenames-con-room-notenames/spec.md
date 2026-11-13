---
kind: standard
---

# Unificar lobby noteNames con room noteNames

## Objetivo

Unificar los nombres de notas musicales en `lib/i18n/` eliminando la clave duplicada `lobby.noteNames` y apuntando los widgets y pruebas de `lobby` a `t.room.noteNames`, resolviendo `P84` sin modificar `features/room/`.

## Fuera de alcance

- Modificar archivos dentro de `lib/features/room/` o `test/features/room/`.
- Eliminar otras claves de `i18n` como `room.internet.*` (atendidas en otro cambio).

## Supuestos

- A1: `room.noteNames` ya contiene exactamente los mismos 12 nombres de notas en español (`strings.i18n.json`) e inglés (`strings_en.i18n.json`) que `lobby.noteNames`.
- A2: Fuera de `lib/i18n/`, las únicas referencias a `lobby.noteNames` en el repositorio están en `room_note_label.dart`, `fifths_clock.dart`, `lobby_tuner.dart` y `fifths_clock_test.dart`.

## Criterios de aceptación

- AC1: CUANDO se regeneran las traducciones con `dart run slang` ENTONCES `lobby.noteNames` ya no existe en `strings.i18n.json`, `strings_en.i18n.json`, `strings_es.g.dart` ni `strings_en.g.dart`, mientras `room.noteNames` permanece intacto.
- AC2: CUANDO se usan `RoomNoteLabels.localizedName`, `FifthsClock` y `LobbyTuner` ENTONCES leen los nombres de las notas desde `t.room.noteNames` en español e inglés sin modificar `features/room/`.
- AC3: CUANDO se ejecutan `flutter analyze` y `flutter test` ENTONCES pasan sin errores ni advertencias, incluyendo `fifths_clock_test.dart` y `new_room_test.dart`.

## Archivos

- modificar lib/features/lobby/presentation/widgets/room_note_label.dart — usar `t.room.noteNames` en `RoomNoteLabels.localizedName`
- modificar lib/features/lobby/presentation/widgets/fifths_clock.dart — usar `t.room.noteNames` en `FifthsClock`
- modificar lib/features/lobby/presentation/widgets/lobby_tuner.dart — usar `t.room.noteNames` en `LobbyTuner`
- modificar test/features/lobby/presentation/fifths_clock_test.dart — actualizar referencias de `t.lobby.noteNames` a `t.room.noteNames`
- modificar lib/i18n/strings.i18n.json — eliminar la clave duplicada `lobby.noteNames`
- modificar lib/i18n/strings_en.i18n.json — eliminar la clave duplicada `lobby.noteNames`
- modificar lib/i18n/strings_es.g.dart — salida regenerada por `dart run slang`
- modificar lib/i18n/strings_en.g.dart — salida regenerada por `dart run slang`

## Tareas

- [x] T1: Apuntar los widgets y pruebas de `lobby` a `t.room.noteNames`
  - files: lib/features/lobby/presentation/widgets/room_note_label.dart, lib/features/lobby/presentation/widgets/fifths_clock.dart, lib/features/lobby/presentation/widgets/lobby_tuner.dart, test/features/lobby/presentation/fifths_clock_test.dart
  - ac: AC2, AC3
  - verify: flutter analyze && flutter test test/features/lobby/presentation/fifths_clock_test.dart test/features/lobby/presentation/new_room_test.dart
- [x] T2: Eliminar `lobby.noteNames` de los archivos i18n y regenerar con `slang`
  - files: lib/i18n/strings.i18n.json, lib/i18n/strings_en.i18n.json, lib/i18n/strings_es.g.dart, lib/i18n/strings_en.g.dart
  - ac: AC1, AC3
  - verify: dart run slang && flutter analyze && flutter test

## Cierre

### Resumen

Se eliminó la clave duplicada `lobby.noteNames` de `lib/i18n/strings.i18n.json` y `lib/i18n/strings_en.i18n.json`, se regeneraron los archivos de `slang` y se actualizaron `RoomNoteLabels`, `FifthsClock`, `LobbyTuner` y `fifths_clock_test.dart` para leer `t.room.noteNames`, resolviendo `P84` sin tocar `features/room/`.

### Desviaciones

Ninguna respecto al plan aprobado (el carril se ajustó de `quick` a `standard` antes de proponer por cantidad de archivos de código; `dart run slang` actualizó además `lib/i18n/strings.g.dart` en el conteo de cadenas).

### Decisiones

- Se mantuvo `room.noteNames` como fuente única en `i18n` y se migraron los consumidores de `lobby` para no modificar el módulo `features/room/`.

### Pendientes

- Ninguno nuevo. Resolver `P84` en `specty memory` tras el aterrizaje en `develop`.
