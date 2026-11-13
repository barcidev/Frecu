---
kind: standard
---

# Unificar noteNames y limpiar textos room.internet en i18n

## Objetivo

Eliminar los textos en desuso `room.internet.*` y `room.sheets.invite.internet.andWifi` junto con la rama «y Wi-Fi» de `InviteSheet`, ya que una frecu por internet no usa red local compartida, resolviendo `P155`.

## Fuera de alcance

- Unificar `lobby.noteNames` con `room.noteNames` (`P84`, queda para otro cambio).
- Modificar la ficha de invitación o la red Wi-Fi en frecus locales.

## Supuestos

- A1: `room.internet.*` solo se referencia en `internet_room_ui_test.dart` para comprobar que el aviso no aparece, y `room.sheets.invite.internet.andWifi` solo se usa en la rama `if (room.wifi case final wifi?)` de `InviteSheet` cuando `internet` es verdadero.

## Criterios de aceptación

- AC1: CUANDO se abre `InviteSheet` en una frecu por internet (incluso si `room.wifi` tiene valor) ENTONCES la celda de conexión solo muestra `Internet` sin la línea `y Wi-Fi «…»`.
- AC2: CUANDO se regeneran las traducciones con `dart run slang` ENTONCES no existen `room.internet` ni `room.sheets.invite.internet.andWifi` en `strings.i18n.json`, `strings_en.i18n.json` ni en los archivos `.g.dart` generados.
- AC3: CUANDO se ejecutan `flutter analyze` y `flutter test` ENTONCES pasan sin errores y `internet_room_ui_test.dart` comprueba la ausencia del aviso de red sin internet sin depender de las claves eliminadas.

## Archivos

- modificar lib/features/room/presentation/widgets/invite_sheet.dart — eliminar la rama `if (room.wifi case final wifi?)` que mostraba `andWifi` en frecus por internet
- modificar test/features/room/presentation/internet_room_ui_test.dart — comprobar la ausencia del aviso sin `t.room.internet.cutTitle` y verificar que en frecu por internet no aparece `y Wi-Fi` aunque `room.wifi` esté presente
- modificar lib/i18n/strings.i18n.json — eliminar `room.sheets.invite.internet.andWifi` y `room.internet`
- modificar lib/i18n/strings_en.i18n.json — eliminar `room.sheets.invite.internet.andWifi` y `room.internet`
- modificar lib/i18n/strings.g.dart — salida regenerada por `dart run slang`
- modificar lib/i18n/strings_es.g.dart — salida regenerada por `dart run slang`
- modificar lib/i18n/strings_en.g.dart — salida regenerada por `dart run slang`

## Tareas

- [x] T1: Quitar la rama «y Wi-Fi» de `InviteSheet` y desvincular `internet_room_ui_test.dart` de `t.room.internet`
  - files: lib/features/room/presentation/widgets/invite_sheet.dart, test/features/room/presentation/internet_room_ui_test.dart
  - ac: AC1, AC3
  - verify: flutter analyze && flutter test test/features/room/presentation/internet_room_ui_test.dart
- [x] T2: Eliminar `room.internet.*` y `room.sheets.invite.internet.andWifi` de los i18n y regenerar `slang`
  - files: lib/i18n/strings.i18n.json, lib/i18n/strings_en.i18n.json, lib/i18n/strings.g.dart, lib/i18n/strings_es.g.dart, lib/i18n/strings_en.g.dart
  - ac: AC2, AC3
  - verify: dart run slang && flutter analyze && flutter test test/features/room/presentation/internet_room_ui_test.dart

## Cierre

### Resumen

Se eliminaron los textos en desuso `room.internet.*` y `room.sheets.invite.internet.andWifi` de `strings.i18n.json` y `strings_en.i18n.json`, se regeneraron las traducciones con `dart run slang`, se quitó la rama «y Wi-Fi» en `InviteSheet` para frecus por internet y se actualizó `internet_room_ui_test.dart` para comprobar que no aparecen ni el subtítulo de Wi-Fi ni el aviso eliminado, pasando `flutter analyze` y los 1471 tests de `flutter test`.

### Desviaciones

- Se restringió el cambio exclusivamente a `P155` (módulos `i18n` y `room`), dejando `P84` (`lobby.noteNames` / `room_note_label.dart`) fuera para otro cambio separado por el límite de 2 módulos.
- En T1, `AC3` ya existía en `internet_room_ui_test.dart` y se actualizó para verificar el texto literal en lugar de `t.room.internet.cutTitle`; `AC2` se verificó mediante `dart run slang` y `flutter analyze`.

### Decisiones

- Reemplazar `t.room.internet.cutTitle` en `internet_room_ui_test.dart` por el literal `'La red de Frecu no tiene internet'` para mantener la aserción de ausencia sin depender de claves eliminadas.

### Pendientes

- Resolver `P84` (unificar `lobby.noteNames` con `room.noteNames`) en un cambio independiente sobre `lobby`, `room` e `i18n`.
