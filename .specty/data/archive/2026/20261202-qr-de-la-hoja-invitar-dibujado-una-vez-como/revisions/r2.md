---
kind: standard
---

# QR de la hoja Invitar dibujado una vez como imagen (P446)

## Objetivo

Que la hoja Invitar abierta deje de costarle al raster lo que cuestan los ~1.200–2.100 `drawCircle` del QR en cada cuadro (con Impeller no hay caché de raster y el haz anima la pantalla): el código se dibuja una vez por invitación, tamaño y densidad en una imagen, y en pantalla queda un solo `drawImageRect`. Lo que se ve no cambia; la meta es raster p50 ≤ 3 ms con la hoja en reposo (hoy 5,8 ms en el Samsung SM-S948B).

## Fuera de alcance

- El aspecto del QR, la marca del centro, el haz, la sombra del marco y el desenfoque de `FrSheet`.
- Cambiar `InviteQrPainter` (sigue siendo la fuente del dibujo) o las pruebas aprobadas P110 (`invite_qr_painter_test.dart`) y AC2 de C2 (`invite_qr_paint_once_test.dart`).
- Dividir `invite_sheet.dart` (P447): solo se añaden unas líneas a `InviteQr`.
- El permiso de notificaciones (P477), que es otro cambio, y `room_provider.dart`.
- Medir en el teléfono: lo hace la sesión principal al terminar.

## Supuestos

- A1: El coste de raster de la hoja Invitar frente a «Cerrar frecu» (5,8 ms frente a 2,6 ms con el mismo desenfoque) viene de reproducir en cada cuadro los `drawCircle` del QR; una imagen hecha una vez lo baja a ≤ 3 ms.
  - impacto: alto
- A2: `SnapshotWidget` del framework, con un `SnapshotController(allowSnapshotting: true)`, hace lo que pide el enfoque: pinta el hijo una vez con `toImageSync` al `devicePixelRatio` de `MediaQuery`, lo muestra con un solo `drawImageRect`, rehace la imagen si cambian la densidad o (con `autoresize`) el tamaño, y la libera al rehacerla o al desmontarse. No la rehace cuando el hijo se repinta, así que el `State` de `InviteQr` llama a `clear()` cuando cambia la invitación.
  - impacto: alto
- A3: El `CustomPaint` con `Key('invite_qr_code')` e `InviteQrPainter` sigue en el árbol como hijo del `SnapshotWidget`: las pruebas P110 (el `paints` sobre ese `CustomPaint` llama a su `paint`) y AC2 de C2 (cuenta sus `paint` con `debugOnProfilePaint`, que también se cuentan al hacer la imagen) siguen valiendo sin cambios.
- A4: Dentro del QR no hay vistas de plataforma, así que `SnapshotMode.normal` no lanza error.
- A5: La imagen ocupa ~1,4 MB (600 × 600 px a densidad 3) mientras la hoja está abierta, y se libera al cerrarla.

## Criterios de aceptación

- AC1: CUANDO la hoja Invitar muestra el QR ENTONCES el código llega a la pantalla como una sola imagen (un `drawImageRect`) y no como los cientos de `drawCircle` de sus módulos.
- AC2: CUANDO el haz avanza o la hoja se reconstruye con la misma invitación ENTONCES no se crea otra imagen del QR; CUANDO cambia la invitación o el `devicePixelRatio` ENTONCES se crea una sola imagen nueva, a esa densidad, y se libera la anterior.
- AC3: CUANDO el QR sale de la pantalla (se cierra la hoja) ENTONCES se liberan todas las imágenes que creó.
- AC4: CUANDO se compara lo que se ve con lo que pinta `InviteQrPainter` a la misma densidad, con la primera invitación y tras cambiarla, ENTONCES los píxeles coinciden.
- AC5: CUANDO la hoja Invitar está abierta y en reposo en el Samsung SM-S948B (120 Hz, Impeller) ENTONCES el raster p50 queda en ≤ 3 ms.
  - test: manual

## Diseño

- En `_InviteQrState`, el `CustomPaint` del QR (misma `Key('invite_qr_code')`, mismo `InviteQrPainter`, mismo `Semantics` y mismo `RepaintBoundary`) pasa a ser hijo de un `SnapshotWidget(controller: _snapshot, autoresize: true)`.
- `_snapshot` es un `SnapshotController(allowSnapshotting: true)` del `State`: `didUpdateWidget` le pide `clear()` cuando cambia `data` (junto con la nueva codificación) y `dispose` lo libera.
- Las imágenes las crea y libera el propio `SnapshotWidget` (`toImageSync` y `dispose` en su render object); no hay caché propia ni código nuevo de imágenes.
- Las pruebas nuevas observan las imágenes con `FlutterMemoryAllocations` (eventos `ObjectCreated` y `ObjectDisposed` de `ui.Image`), cuentan llamadas con `paintsExactlyCountTimes` y comparan píxeles del `RepaintBoundary` del QR (`toImage`) con `InviteQrPainter.paint` grabado a la misma densidad.

## Archivos

- modificar lib/features/room/presentation/widgets/invite_sheet.dart — el QR de `InviteQr` dentro de un `SnapshotWidget` con su controlador, que se limpia al cambiar la invitación
- crear test/features/room/presentation/invite_qr_snapshot_test.dart — una sola imagen en pantalla, cuándo se crea y se libera, y mismos píxeles que el pintor

## Tareas

- [x] T1: QR de la hoja Invitar pintado una vez en una imagen
  - files: lib/features/room/presentation/widgets/invite_sheet.dart, test/features/room/presentation/invite_qr_snapshot_test.dart
  - ac: AC1, AC2, AC3, AC4, AC5
  - verify: flutter test test/features/room/presentation/invite_qr_snapshot_test.dart test/features/room/presentation/invite_qr_paint_once_test.dart test/features/room/presentation/invite_qr_painter_test.dart test/features/room/presentation/invite_qr_dialog_test.dart test/features/room/presentation/room_sheets_test.dart test/features/lobby/presentation/room_note_flow_test.dart

## Riesgos

- R1: Si el raster no baja a ≤ 3 ms (A1 falso), el coste está en otra parte de la hoja (sombra de `blurRadius: 60` o el haz) — la medición de la sesión principal lo dirá y quedará como pendiente.
- R2: `toImageSync` sin GPU disponible (iOS en segundo plano) da una imagen en error — la imagen solo se hace al pintar la hoja, con la app delante; es el mismo mecanismo que usan las transiciones de página de Android del framework.
- R3: La imagen se dibuja con filtro medio: si el QR cae en una posición de píxel fraccionaria se suaviza un poco el borde de los puntos — imperceptible y no afecta al escaneo; AC4 comprueba la igualdad en posición entera.

## Cierre

### Resumen

El `CustomPaint` del QR de `InviteQr` (misma `Key('invite_qr_code')` y mismo `InviteQrPainter`) va dentro de un `SnapshotWidget` con `autoresize`, cuyo `SnapshotController` vive en el `State`: se limpia (`clear()`) cuando cambia la invitación y se libera en `dispose`. Los módulos se pintan una vez por invitación, tamaño y densidad en una imagen y en pantalla quedan como un solo `drawImageRect`. La prueba nueva `invite_qr_snapshot_test.dart` comprueba 1 `drawImageRect` y 0 `drawCircle` en el QR, que el haz y la misma invitación no crean imágenes, que otra invitación u otro `devicePixelRatio` crean una sola (a esa densidad) y liberan la anterior, que al salir se liberan todas, y que los píxeles coinciden con `InviteQrPainter` antes y después de cambiar la invitación; quitando el `clear()` fallan AC2, AC3, AC4 y la AC2 de C2. Las pruebas aprobadas P110 e `invite_qr_paint_once_test.dart` siguen verdes sin cambios.

### Desviaciones

- Se quitó `isComplex: true` del `CustomPaint`: era una pista para la caché de raster, que dentro del `SnapshotWidget` ya no aplica (el pintor solo pinta al hacer la imagen).

### Decisiones

- `SnapshotWidget` del framework en lugar de una caché propia con `PictureRecorder` y `toImageSync`: hace lo mismo (imagen por tamaño y densidad, `drawImageRect`, `dispose` al rehacerla o desmontarse) sin código de imágenes propio, y deja el `CustomPaint` con `InviteQrPainter` en el árbol, así que no hubo que desbloquear P110 ni la prueba de C2.
- Las pruebas observan las imágenes con `FlutterMemoryAllocations` (eventos de `ui.Image`) en lugar de leer el estado privado del `SnapshotWidget`.

### Pendientes

- P481: medir en el Samsung SM-S948B el raster p50 de la hoja Invitar en reposo (AC5, meta ≤ 3 ms); lo hace la sesión principal.
- P447: `invite_sheet.dart` (658 líneas) sigue mezclando varias piezas; dividirlo en un cambio propio.
