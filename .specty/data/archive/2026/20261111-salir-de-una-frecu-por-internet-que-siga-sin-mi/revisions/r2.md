---
kind: standard
---

# Salir de una frecu por internet: «Que siga sin mí» y el botón de la cabecera

## Objetivo

En una frecu por internet, el anfitrión que sale ve «¿Qué pasa con la frecu?» con «Que siga sin mí» y, al seguir, «¿Quién lleva la frecu?» con quienes tienen la app, como en una Wi-Fi compartida (P298). Hoy solo ve «Cerrar la frecu para todos» porque `_heirs` de `room_page.dart` exige una frecu local desde C4, y C6 (traspaso por internet) no lo amplió aunque el traspaso por internet ya funciona en datos. Además, el botón «Salir de la frecu» de la cabecera debe abrir esa misma hoja en una sala por internet con «Compartir audio», micrófono abierto y gente hablando, como hace el botón Atrás (P299).

## Fuera de alcance

- Cambios en datos, protocolo o Worker: `handOverAndLeave`, `SignalingServerDataSource.handOver` y el relé de quien toma la frecu (`InternetHandover.openRelay`) ya hacen el traspaso voluntario por internet (`internet_handover_test.dart`, AC7 de la épica).
- Textos nuevos: las hojas de salir, de traspaso y el aviso de quien la recibe sirven igual por internet (el enlace y el QR siguen siendo los mismos).
- Que un invitado web reciba la frecu: no está en la sucesión y no se ofrece.
- El sensor de proximidad (`FrecuProximity`, «Teléfono en la oreja»): si el teléfono real muestra que es la causa de P299, el arreglo se decide aparte con el usuario.

## Supuestos

- A1: La sucesión por internet (`RoomSuccession` del anfitrión) lista al anfitrión y a quienes entraron con la app, sin los invitados web (`SignalingServerDataSource._enlist`).
  - impacto: alto
- A2: `Room.handover` es verdadero en toda frecu por internet, así que basta quitar la condición `reach == local` de `_heirs`.
  - impacto: alto
- A3: P299 no se reproduce en una prueba de widget: con la sala por internet, «Compartir audio», micrófono abierto, cinco personas y cambios de quién habla durante el toque, el botón de la cabecera abre la hoja (verificado antes de la spec). La causa más probable en el Samsung está fuera de Flutter: con el altavoz y «Teléfono en la oreja» activo, `FrecuProximity` mantiene `PROXIMITY_SCREEN_OFF_WAKE_LOCK`, y acercar el dedo a la parte de arriba de la pantalla puede leerse como «cerca», apagar la pantalla y cancelar el toque (Atrás, abajo, no lo sufre). Sin confirmarlo en el teléfono, este cambio no lo toca.
  - impacto: alto

## Criterios de aceptación

- AC1: CUANDO el anfitrión de una frecu por internet toca Salir y hay otras personas con la app ENTONCES ve «¿Qué pasa con la frecu?» con «Que siga sin mí» (marcada) y «Cerrarla para todos»; al seguir con la primera ve «¿Quién lleva la frecu?» solo con quienes tienen la app (sin los invitados web ni él mismo), con quien lleva más tiempo sugerida; «Pasar a «nombre» y salir» pasa la frecu a esa persona y vuelve al inicio sin la pantalla de cierre.
- AC2: CUANDO el anfitrión de una frecu por internet toca Salir y solo quedan invitados web ENTONCES ve la hoja «Cerrar la frecu para todos» de siempre, sin «¿Qué pasa con la frecu?».
- AC3: CUANDO en una frecu por internet con el botón «Compartir audio», micrófono abierto y gente hablando el anfitrión toca «Salir de la frecu» en la cabecera ENTONCES se abre la misma hoja que con el botón Atrás («¿Qué pasa con la frecu?»).
- AC4: CUANDO se prueba en el Samsung real con la app del iPhone y tres invitados web ENTONCES el anfitrión pasa la frecu por internet al iPhone desde la cabecera, y los invitados web siguen en la frecu con el nuevo anfitrión.
  - test: manual

## Diseño

- `_heirs` (`room_page.dart`) deja de exigir `room.reach == RoomReach.local`: basta `room.handover` y la sucesión con traspaso. Sin otras personas en la sucesión (solo invitados web) sigue siendo nulo y se ve la hoja de cerrar. Se actualiza su comentario y se quita el import de `RoomReach` si queda sin uso.
- La prueba nueva replica la de `room_handover_ui_test.dart` con una frecu por internet (`internetId`), dos personas con la app y dos invitados web, `shareAudioAvailableProvider` y el repositorio falso de compartir audio, micrófono abierto y un flujo de quién habla que cambia entre el toque y su final (`startGesture`). Atrás se prueba con `tester.binding.handlePopRoute()`.

## Archivos

- modificar lib/features/room/presentation/pages/room_page.dart — ofrecer el traspaso al salir también en una frecu por internet (`_heirs`).
- crear test/features/room/presentation/leave_internet_ui_test.dart — salir de una frecu por internet: traspaso (AC1), solo invitados web (AC2) y botón de la cabecera con gente hablando (AC3).

## Tareas

- [x] T1: Ofrecer «Que siga sin mí» al salir de una frecu por internet, también desde la cabecera
  - files: lib/features/room/presentation/pages/room_page.dart, test/features/room/presentation/leave_internet_ui_test.dart
  - ac: AC1, AC2, AC3, AC4
  - verify: flutter test test/features/room/presentation/leave_internet_ui_test.dart test/features/room/presentation/room_handover_ui_test.dart test/features/room/presentation/share_audio_ui_test.dart

## Riesgos

- R1: P299 tiene otra causa en el teléfono — AC4 lo comprueba en el Samsung antes de aceptar; si la causa es el sensor de proximidad, se anota y se decide con el usuario.

## Cierre

### Resumen

En una frecu por internet, el anfitrión que sale ya ve «¿Qué pasa con la frecu?» con «Que siga sin mí» y, al seguir, «¿Quién lleva la frecu?» solo con quienes tienen la app. El getter `_heirs` de `room_page.dart` ya no exige una frecu local, solo `room.handover` y una sucesión con más personas. Con solo invitados web, la hoja sigue siendo «Cerrar la frecu para todos». La prueba `leave_internet_ui_test.dart` cubre AC1–AC3. Con «Compartir audio», micrófono abierto, cinco personas y cambios de quién habla durante el toque, el botón de la cabecera abre la misma hoja que Atrás. Las pruebas de `test/features/room/presentation` (286) y `specty check` pasan. AC4 queda para el Samsung real.

### Desviaciones

- Ninguna.

### Decisiones

- No se tocó la cabecera ni `_confirmLeave` por P299: en pruebas de widget el botón abre la hoja con los mismos valores que Atrás, y no hay una causa en el código de Flutter que arreglar.

### Pendientes

- P299 sin causa confirmada: la sospecha es el bloqueo `PROXIMITY_SCREEN_OFF_WAKE_LOCK` de `FrecuProximity`, activo con altavoz y «Teléfono en la oreja», que puede cancelar un toque cerca del sensor, arriba de la pantalla. Comprobarlo en el Samsung (logcat de proximidad, o repetir con «Teléfono en la oreja» apagado).
- AC4: probar en el Samsung el traspaso por internet al iPhone desde la cabecera, con invitados web.
