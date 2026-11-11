---
kind: standard
---

# Tarjeta de la nota fuera de la cabecera de la frecu

## Objetivo

La frecu activa vuelve a mostrar la tarjeta con la nota y sus Hz, pero ya no en la cabecera junto al título (que conserva todo su ancho), sino en la esquina inferior izquierda del área de la malla, simétrica a la etiqueta «Por internet».

## Fuera de alcance

- Cambiar la fila del título de la cabecera (`RoomHeader`): queda como está, sin la tarjeta.
- Cambiar el diseño de la tarjeta (64×50, Hz arriba, nota en Doto abajo) ni cómo se calcula la nota.
- Mostrar la nota en la hoja de invitar o en la frecu cerrada (ya la muestran).

## Supuestos

- A1: La esquina inferior izquierda del área de la malla está libre: los avisos van arriba y «Por internet» abajo a la derecha.
  - impacto: alto
- A2: La tarjeta recupera el widget `RoomNoteChip` del commit e9d58ec sin cambios visuales, en su propio archivo.
- A3: Sin nota (unión por IP de una versión anterior) no se muestra la tarjeta.

## Criterios de aceptación

- AC1: CUANDO la frecu activa tiene nota ENTONCES la pantalla muestra la tarjeta de la nota con sus Hz redondeados en mayúsculas y la nota con su alteración y su octava, con la etiqueta accesible «Nota <nota><octava>, <hz> Hz» («Note …» en inglés), en la esquina inferior izquierda del área de la malla y no dentro de la cabecera.
- AC2: CUANDO se muestra la cabecera de la frecu ENTONCES no contiene la tarjeta de la nota ni sus Hz, y se leen el nombre de la frecu y la línea del anfitrión como antes.
- AC3: CUANDO la frecu activa no tiene nota ENTONCES no aparece la tarjeta ni ningún texto de Hz.

## Diseño

- Nuevo `lib/features/room/presentation/widgets/room_note_chip.dart` con `RoomNoteChip` (key `room_note_chip`), igual al borrado en e9d58ec; reutiliza `RoomNoteName` de `room_header.dart`.
- En `_meshArea` de `room_page.dart`: `if (room?.note case final note?) Positioned(left: 18, bottom: 4, child: RoomNoteChip(note: note))`, simétrico a `InternetRoomTag` (`right: 18, bottom: 4`).
- Cadenas en `room.noteChip`: `hz` («$value Hz» / «$value Hz») y `label` («Nota $note, $hz Hz» / «Note $note, $hz Hz»); se regenera slang.
- El doc comment de `RoomHeader` dice que la nota va en la esquina inferior izquierda de la malla.

## Archivos

- crear lib/features/room/presentation/widgets/room_note_chip.dart — widget de la tarjeta de la nota
- modificar lib/features/room/presentation/pages/room_page.dart — colocar la tarjeta en la esquina inferior izquierda de la malla
- modificar lib/features/room/presentation/widgets/room_header.dart — doc comment de dónde va la nota
- modificar lib/i18n/strings.i18n.json — cadenas de la tarjeta (es)
- modificar lib/i18n/strings_en.i18n.json — cadenas de la tarjeta (en)
- modificar lib/i18n/strings.g.dart — slang regenerado
- modificar lib/i18n/strings_es.g.dart — slang regenerado
- modificar lib/i18n/strings_en.g.dart — slang regenerado
- modificar test/features/room/presentation/room_flow_test.dart — la tarjeta aparece en la malla, no en la cabecera
- modificar test/features/room/presentation/ip_join_note_test.dart — la nota del anfitrión se ve en la tarjeta fuera de la cabecera
- modificar test/features/lobby/presentation/new_room_note_test.dart — la nota abierta se ve en la tarjeta fuera de la cabecera

## Tareas

- [x] T1: Tarjeta de la nota en la esquina inferior izquierda de la malla y sus pruebas
  - files: lib/features/room/presentation/widgets/room_note_chip.dart, lib/features/room/presentation/pages/room_page.dart, lib/features/room/presentation/widgets/room_header.dart, lib/i18n/strings.i18n.json, lib/i18n/strings_en.i18n.json, lib/i18n/strings.g.dart, lib/i18n/strings_es.g.dart, lib/i18n/strings_en.g.dart, test/features/room/presentation/room_flow_test.dart, test/features/room/presentation/ip_join_note_test.dart, test/features/lobby/presentation/new_room_note_test.dart
  - ac: AC1, AC2, AC3
  - verify: flutter test test/features/room/presentation/room_flow_test.dart test/features/room/presentation/ip_join_note_test.dart test/features/lobby/presentation/new_room_note_test.dart test/features/room/presentation/room_sheets_test.dart test/features/room/presentation/room_closure_test.dart

## Riesgos

- R1: En pantallas pequeñas la tarjeta podría pisar el nodo inferior de la malla — va a la misma altura que «Por internet», que ya convive con la malla.
- R2: `ip_join_note_test` usa la red real (puerto 47800): un simulador iOS con una frecu abierta lo hace fallar sin culpa del cambio — cerrarla antes de verificar.

## Cierre

### Resumen

La tarjeta de la nota (`RoomNoteChip`, Hz arriba y nota en Doto abajo) vuelve a la frecu activa, ahora en su propio archivo y en la esquina inferior izquierda del área de la malla (`Positioned(left: 18, bottom: 4)`), simétrica a «Por internet»; la cabecera conserva todo su ancho para el título. Solo aparece si la frecu tiene nota. Cadenas nuevas `room.noteChip.hz` y `room.noteChip.label` en es y en.

### Desviaciones

- Las dos etiquetas de abajo (nota e «Por internet») salieron de `_meshArea` a `_bottomTags` en `room_page.dart`, porque `_meshArea` superaba el máximo de 50 líneas de `specty check`.

### Decisiones

- Las cadenas van en `room.noteChip` y no en `room.header`, porque la tarjeta ya no está en la cabecera.
- Las pruebas ubican la tarjeta entre la cabecera y los controles, a la izquierda y por debajo del centro de la malla, y nunca dentro de `RoomHeader`.

### Pendientes

- Ver la tarjeta en teléfonos reales, sobre todo en pantallas pequeñas donde podría acercarse al nodo inferior de la malla.
