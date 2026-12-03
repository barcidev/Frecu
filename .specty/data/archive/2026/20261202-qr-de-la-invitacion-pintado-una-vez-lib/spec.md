---
kind: standard
epic: 20261202-fluidez-60-fps-y-fallos
slice: C2
---

# QR de la invitación pintado una vez (`lib/features/room/presentation/widgets/invite_sheet.dart` y su prueba)

## Objetivo

Que la hoja Invitar deje de repintar el QR (unos 1.200–2.100 círculos) y su sombra difuminada con cada tic del haz que lo recorre, y de codificarlo de nuevo en cada `build`. El QR se codifica una vez por invitación, el haz se repinta solo y lo que se ve no cambia.

## Fuera de alcance

- El aspecto del QR, de la marca del centro, del haz y de la sombra del marco: solo cuándo se pinta, no qué se pinta.
- Pintar los módulos en una sola llamada (`drawPoints` con puntas redondas o una imagen): cambiaría la prueba P110 de `invite_qr_painter_test.dart` (`paints..circle`); queda como pendiente si la medición de C13 no llega al raster.
- El resto de la hoja Invitar (`InviteSheet`, enlace, NFC, red y ficha), `FrLoop` y la medición en el teléfono (C13).

## Supuestos

- A1: `QrImage` (paquete `qr`) no define `==`, así que el `shouldRepaint` actual compara por identidad; con la imagen guardada en el `State` y rehecha solo cuando cambia `data`, esa comparación ya es por invitación y no hace falta cambiarla.
  - impacto: alto
- A2: El haz (`FrLoop` con `_ScanBeamPainter`) se repinta por su `repaint`; detrás de su propio `RepaintBoundary` su repintado no sube al marco, así que ni el QR ni la sombra de `blurRadius: 60` se vuelven a pintar con cada tic.
  - impacto: alto
- A3: Un `RepaintBoundary` no cambia los píxeles: el orden del `Stack` (QR, marca, haz encima) se mantiene.
- A4: `RenderCustomPaint` llama a `InviteQrPainter.paint` cada vez que se pinta, así que contar con `debugOnProfilePaint` las veces que se pinta el `CustomPaint` del QR (`invite_qr_code`) es contar las llamadas a `paint` (como en `room_rebuilds_test.dart`).

## Criterios de aceptación

- AC2: CUANDO la hoja Invitar está abierta y el haz avanza ENTONCES el QR se codifica una vez por invitación y su pintor no vuelve a pintar con cada tic (prueba que cuenta las llamadas a `paint`), y se ve igual.

## Diseño

- `InviteQr` pasa a `StatefulWidget` con las mismas constantes públicas (`size`, `paper`, `ink`) y el mismo `data`. Su `State` guarda el `QrImage` de `InviteQrPainter.encode(widget.data)` y lo rehace en `didUpdateWidget` solo si `data` cambió.
- El `CustomPaint` del QR (misma `Key('invite_qr_code')`, mismo `Semantics`) va dentro de un `RepaintBoundary`, con `isComplex: true` como pista de caché de raster; el `Positioned.fill` del haz envuelve el `FrLoop` en otro `RepaintBoundary`.
- `InviteQrPainter` no cambia salvo la documentación de `image` (la instancia guardada por invitación).

## Archivos

- modificar lib/features/room/presentation/widgets/invite_sheet.dart — `InviteQr` con estado que codifica una vez por `data`, y `RepaintBoundary` alrededor del QR y del haz
- crear test/features/room/presentation/invite_qr_paint_once_test.dart — cuenta los `paint` del QR con el haz en marcha, al reconstruirse con la misma invitación y con otra

## Tareas

- [x] T1: QR codificado una vez por invitación y aislado del haz
  - files: lib/features/room/presentation/widgets/invite_sheet.dart, test/features/room/presentation/invite_qr_paint_once_test.dart
  - ac: AC2
  - verify: flutter test test/features/room/presentation/invite_qr_paint_once_test.dart test/features/room/presentation/invite_qr_painter_test.dart test/features/room/presentation/invite_qr_dialog_test.dart test/features/room/presentation/room_sheets_test.dart

## Riesgos

- R1: Con Impeller no hay caché de raster, así que el raster sigue reproduciendo los círculos del QR en cada cuadro aunque el hilo de UI ya no los vuelva a grabar — la medición de C13 lo dirá; si no llega a raster p50 ≤ 3 ms, el siguiente paso es pintar los módulos en una sola llamada (ver Fuera de alcance).
- R2: Pasar `InviteQr` a `StatefulWidget` podría romper a quien lo lee como widget — sus usos (`room_sheets_test.dart`, `invite_qr_dialog_test.dart`, `room_note_flow_test.dart`) solo leen `data`, que sigue igual.

## Cierre

### Resumen

`InviteQr` pasa a `StatefulWidget`: su `State` guarda el `QrImage` de la invitación y solo lo rehace en `didUpdateWidget` si cambia `data`, así que el `shouldRepaint` de `InviteQrPainter` (por identidad) ya no da verdadero en cada `build`. El `CustomPaint` del QR va dentro de un `RepaintBoundary` (con `isComplex: true`) y el `FrLoop` del haz dentro de otro, de modo que cada tic repinta solo el haz, sin el QR ni la sombra de `blurRadius: 60` del marco. La prueba nueva cuenta con `debugOnProfilePaint`: 0 pintados del QR en 20 tics (antes 20), la misma `QrImage` al reconstruirse con la misma invitación y un solo pintado con otra. Las pruebas P110 del pintor, la hoja Invitar, el diálogo del QR, la nota, la red y el traspaso siguen verdes.

### Desviaciones

- El haz se sacó a un método `_beam` del `State` para que `build` quedara en 50 líneas (regla `function-lines`).

### Decisiones

- `InviteQrPainter.shouldRepaint` no cambia: con la imagen guardada por invitación, comparar por identidad ya es comparar por invitación (`QrImage` no define `==`).
- No se pintan los módulos en un `ui.Picture` ni en una sola llamada: cambiaría lo que graba el pintor y la prueba aprobada P110 (`paints..circle`).

### Pendientes

- P446: si la medición de C13 no deja el raster p50 de la hoja Invitar en ≤ 3 ms (con Impeller no hay caché de raster), pintar los módulos en una sola llamada; requiere desbloquear P110.
- P447: `invite_sheet.dart` (648 líneas) mezcla varias piezas; proponer dividirlo en un cambio propio.
