---
kind: standard
epic: 20261111-compartir-el-audio-del-telefono-en-android
slice: C1
---

# Cabecera sin la tarjeta de la nota (`room_header.dart` sin `RoomNoteChip`, y las pruebas que la buscaban: `room_flow_test.dart`, `ip_join_note_test.dart`, `new_room_note_test.dart`)

## Objetivo

La cabecera de la frecu deja de mostrar la tarjeta de la nota y sus Hz, en todos los teléfonos, para que el nombre de la frecu se lea completo y quepa el botón de compartir audio que llega en C5. Es el primer corte de la épica «Compartir el audio del teléfono en Android», con el prototipo aprobado `docs/diseno/prototipo/compartir-audio.html` (pantalla «En iPhone»: cabecera de tres botones sin la tarjeta).

## Fuera de alcance

- Mover la nota y sus Hz a otro lugar de la frecu.
- La hoja de invitar y la pantalla de frecu cerrada: siguen mostrando la nota con `RoomNoteName`.
- La nota como dato de la frecu (`Room.note`, `welcome`, mDNS): no cambia.
- El botón «Compartir audio» de la cabecera (C5).

## Supuestos

- A1: `RoomNoteChip` solo se usa en `room_header.dart` y en las tres pruebas nombradas; `RoomNoteName` se usa además en `invite_sheet.dart` y `room_closed_view.dart`, que no cambian.
- A2: Los textos `room.header.hz` y `room.header.note` solo los usa `RoomNoteChip`; al borrarla quedan sin uso y se quitan de slang (es y en).

## Criterios de aceptación

- AC1: CUANDO se muestra la cabecera de una frecu, en cualquier teléfono y con o sin nota, ENTONCES no aparece la tarjeta de la nota ni sus Hz, y se leen el nombre de la frecu y la línea del anfitrión.

## Diseño

- `RoomHeader.build` quita el bloque `if (note != null) ...[RoomNoteChip, SizedBox]`: la fila queda con el título (`Expanded`) y los tres botones. Se borra la clase `RoomNoteChip` y se actualiza el comentario de la cabecera. `RoomNoteName` se queda igual.
- Se quitan `room.header.hz` y `room.header.note` de `strings.i18n.json` y `strings_en.i18n.json`, y se regenera slang con `dart run slang`.
- Pruebas:
  - `room_flow_test.dart`: las tres pruebas de la cabecera (antes AC5 de C4) pasan a comprobar AC1: con nota Mi4 (es) y F♯5 (en) y sin nota, no hay Hz ni la etiqueta «Nota …»/«Note …», y sí el nombre de la frecu y la línea del anfitrión.
  - `ip_join_note_test.dart`: quien se une por IP sigue llevando la nota del anfitrión en la frecu activa (`roomNotifierProvider`), pero la cabecera ya no la muestra ni dice sus Hz.
  - `new_room_note_test.dart`: la frecu se abre, se publica y queda con la nota de la pantalla; la cabecera ya no la muestra.
  - Se quitan los imports de `room_header.dart` que quedan sin uso.

## Archivos

- modificar lib/features/room/presentation/widgets/room_header.dart — quitar la tarjeta de la nota de la cabecera y borrar `RoomNoteChip`
- modificar lib/i18n/strings.i18n.json — quitar `room.header.hz` y `room.header.note`, sin uso
- modificar lib/i18n/strings_en.i18n.json — quitar `room.header.hz` y `room.header.note`, sin uso
- modificar lib/i18n/strings.g.dart — regenerado por slang
- modificar lib/i18n/strings_es.g.dart — regenerado por slang
- modificar lib/i18n/strings_en.g.dart — regenerado por slang
- modificar test/features/room/presentation/room_flow_test.dart — la cabecera sin tarjeta, con y sin nota, en es y en
- modificar test/features/room/presentation/ip_join_note_test.dart — la nota llega por IP pero la cabecera no la muestra
- modificar test/features/lobby/presentation/new_room_note_test.dart — la nueva frecu abre con su nota, sin tarjeta en la cabecera

## Tareas

- [x] T1: Cabecera sin la tarjeta de la nota y sus pruebas
  - files: lib/features/room/presentation/widgets/room_header.dart, lib/i18n/strings.i18n.json, lib/i18n/strings_en.i18n.json, lib/i18n/strings.g.dart, lib/i18n/strings_es.g.dart, lib/i18n/strings_en.g.dart, test/features/room/presentation/room_flow_test.dart, test/features/room/presentation/ip_join_note_test.dart, test/features/lobby/presentation/new_room_note_test.dart
  - ac: AC1
  - verify: flutter test test/features/room/presentation/room_flow_test.dart test/features/room/presentation/ip_join_note_test.dart test/features/lobby/presentation/new_room_note_test.dart test/features/room/presentation/room_sheets_test.dart test/features/room/presentation/room_closure_test.dart

## Riesgos

- R1: T1 cambia pruebas ya aprobadas (`room_flow_test.dart`, `ip_join_note_test.dart` y `new_room_note_test.dart`) porque se quita la tarjeta que buscan. El usuario tiene que desbloquearlas.
- R2: Las pruebas de la frecu usan el puerto 47800: si una frecu sigue abierta en un simulador iOS, fallan sin que sea por este cambio.

## Cierre

### Resumen

- La cabecera de la frecu ya no muestra la tarjeta de la nota ni sus Hz, en todos los teléfonos: queda el nombre de la frecu con la línea del anfitrión y los tres botones (Mensajes, Invitar, Salir). Se borró `RoomNoteChip`; `RoomNoteName` sigue en la hoja de invitar y en la frecu cerrada.
- Se quitaron de slang (es y en) `room.header.hz` y `room.header.note`, que solo usaba la tarjeta.
- `room_flow_test.dart`, `ip_join_note_test.dart` y `new_room_note_test.dart` comprueban AC1: con nota (Mi4 en es, F♯5 en en, La5 por IP, Mi4 y Mi5 al abrir) y sin nota, la cabecera no tiene Hz ni la etiqueta «Nota …», y sí el nombre y el anfitrión. La nota sigue llegando a la frecu activa. Pasan las cinco pruebas de la verificación (37) y `flutter analyze` sin avisos.

### Desviaciones

- Ninguna respecto al plan. Las aserciones que buscaban la tarjeta («330 HZ», «Mi», «4», la etiqueta «Nota Mi4, 330 Hz» y las de F♯5) se cambiaron por sus contrarias: es lo que pide AC1, no un debilitamiento.

### Decisiones

- La prueba de unión por IP se llama «AC1 y AC2» porque sigue comprobando su AC2 anterior (la frecu activa lleva la nota del anfitrión) y ahora también AC1; su cabecera de comentario dice ya «lleva» en vez de «muestra en la cabecera».

### Pendientes

- Ver en teléfonos reales que el nombre de la frecu se lee completo sin la tarjeta (se probará junto con C5, cuando llegue el cuarto botón).
