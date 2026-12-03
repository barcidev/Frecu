---
kind: standard
epic: 20261202-fluidez-60-fps-y-fallos
slice: C14
---

# Lo que C4 no abarcó por el límite de 2 módulos: `select` de lo que pintan en la hoja y la tira del audio compartido, y `MediaQuery.paddingOf`/`viewPaddingOf`/`viewInsetsOf` en `FrSheet` (`share_audio_sheet.dart`, `shared_audio_strip.dart`, `fr_sheet.dart`; sus pruebas)

## Objetivo

Que la hoja «Compartir audio», la franja del audio compartido y las hojas de Portadora dejen de reconstruirse por datos que no pintan, sin cambiar lo que se ve: hoy la hoja y la franja vigilan todo el estado del audio compartido, cuyo nivel llega 10 veces por segundo aunque solo lo pinta el medidor de la franja propia, y la transición de `FrSheetRoute` depende de todo el `MediaQuery` aunque solo usa los rellenos y el teclado.

## Fuera de alcance

- Cambiar el aspecto o el comportamiento de la hoja, las franjas o la transición de las hojas: solo cuándo se reconstruyen o repintan.
- El provider `SharedAudio` y su estado (`share_audio_provider.dart`): el nivel sigue en `SharedAudioState`.
- Otros `MediaQuery.of` fuera de `fr_sheet.dart` y el resto de hallazgos de la épica (otros cortes).

## Supuestos

- A1: En Riverpod 3, `ref.watch(provider.select(...))` solo reconstruye cuando cambia el valor elegido (por `==`), y un record de Dart se compara por valor.
- A2: `MediaQuery.paddingOf`, `viewPaddingOf`, `viewInsetsOf` y `maybeDisableAnimationsOf` hacen que el elemento dependa solo de ese aspecto del `MediaQuery` (`InheritedModel`).
- A3: El nivel solo lo pinta el medidor de la franja propia (`_LevelBars`), y `OwnSharedAudioStrip.level` debe seguir dando el nivel actual, porque lo lee `shared_audio_strip_test.dart`.
  - impacto: alto
- A4: Los `build` y los repintados se cuentan como en `room_rebuilds_test.dart` y `audio_route_bars_test.dart`: `debugOnRebuildDirtyWidget` y `debugOnProfilePaint`.

## Criterios de aceptación

- AC1: CUANDO cambian el nivel, las personas que oyen, el volumen o el silencio con la hoja «Compartir audio» abierta ENTONCES la hoja no se reconstruye (prueba que cuenta los `build`); CUANDO cambia quién comparte o empieza a pedirse el permiso ENTONCES se reconstruye y lo muestra como hoy.
- AC2: CUANDO este teléfono comparte y cambia solo el nivel ENTONCES ni `SharedAudioStrip` ni la franja propia se reconstruyen y solo el medidor se repinta con el nivel nuevo; el volumen y el silencio tampoco la reconstruyen; CUANDO cambian las personas que oyen ENTONCES la franja propia lo muestra. CUANDO otra persona comparte ENTONCES la franja ajena no se reconstruye con el nivel ni las personas, y sí con el volumen y el silencio.
- AC3: CUANDO cambia un dato del `MediaQuery` que la hoja no usa (p. ej. el formato de 24 h) con una hoja abierta ENTONCES la transición de `FrSheetRoute` no se reconstruye (prueba que cuenta los `build`); CUANDO cambian los rellenos del sistema o el teclado ENTONCES la hoja se recoloca como hoy: arriba 8 px más el relleno, abajo 8 px más el `viewPadding` y el teclado.

## Diseño

- `ShareAudioSheet`: vigila `sharedAudioProvider.select((s) => (mine: s.mine, sharer: s.theirs?.sharerId, starting: s.starting))`; `_action` recibe esos datos en vez de todo el estado.
- `SharedAudioStrip` pasa a `ConsumerStatefulWidget` con la misma API: vigila `select` de `share`; con la franja propia, también `listeners`; con la ajena, `(shownVolume, muted)`. El nivel va a un `ValueNotifier<double>` del estado, que alimenta `ref.listenManual(sharedAudioProvider.select((s) => s.level), …, fireImmediately: true)`, y que solo escucha el medidor; se libera en `dispose`.
- `OwnSharedAudioStrip` recibe `levels: ValueListenable<double>` en lugar de `level: double`, y `level` pasa a ser un getter con el valor actual. `_LevelBarsPainter` repinta con `Listenable.merge([seconds, levels])` y lee el nivel al pintar: un nivel nuevo solo repinta el medidor detrás de su `RepaintBoundary`.
- `FrSheetRoute.buildTransitions`: `MediaQuery.paddingOf(context).top`, `MediaQuery.viewPaddingOf(context).bottom` y `MediaQuery.viewInsetsOf(context).bottom` en vez de `MediaQuery.of(context)`; los rellenos no cambian.

## Archivos

- modificar lib/features/share_audio/presentation/widgets/share_audio_sheet.dart — `select` de quién comparte, si es propio y si se pide el permiso
- modificar lib/features/share_audio/presentation/widgets/shared_audio_strip.dart — `select` de lo que pinta cada franja y el nivel solo en el medidor
- modificar lib/core/design/widgets/fr_sheet.dart — `MediaQuery` por aspecto en la transición de `FrSheetRoute`
- crear test/features/share_audio/presentation/share_audio_rebuilds_test.dart — conteo de `build` de la hoja y las franjas, y repintado del medidor
- crear test/core/design/widgets/fr_sheet_media_test.dart — conteo de `build` de la transición y posición de la hoja con rellenos y teclado

## Tareas

- [x] T1: Hoja y franjas del audio compartido con `select`, y el nivel solo en el medidor
  - files: lib/features/share_audio/presentation/widgets/share_audio_sheet.dart, lib/features/share_audio/presentation/widgets/shared_audio_strip.dart, test/features/share_audio/presentation/share_audio_rebuilds_test.dart
  - ac: AC1, AC2
  - verify: flutter test test/features/share_audio/presentation/ test/features/room/presentation/share_audio_ui_test.dart
- [x] T2: Transición de las hojas con el `MediaQuery` por aspecto
  - files: lib/core/design/widgets/fr_sheet.dart, test/core/design/widgets/fr_sheet_media_test.dart
  - ac: AC3
  - verify: flutter test test/core/design/widgets/fr_sheet_test.dart test/core/design/widgets/fr_sheet_media_test.dart

## Riesgos

- R1: El medidor podría dejar de seguir el nivel o quedarse con un notificador viejo al pasar de la franja propia a la ajena — el `ValueNotifier` vive en el estado de `SharedAudioStrip` mientras exista la franja; `shared_audio_strip_test.dart` y `share_audio_ui_test.dart` siguen verdes.
- R2: Un `ref.watch` que solo corre en una rama podría dejar de avisar al cambiar de rama — Riverpod rehace las dependencias en cada `build`, y `share` se vigila siempre.

## Cierre

### Resumen

La hoja «Compartir audio» vigila con `select` solo si comparte este teléfono, quién comparte y si se pide el permiso; `SharedAudioStrip` vigila `share` y, según la franja, las personas (propia) o el volumen y el silencio (ajena). El nivel, que llega 10 veces por segundo, va por un `ValueNotifier` que solo escucha el pintor del medidor (`repaint` con `Listenable.merge`): con la prueba, cinco niveles pasan de 7 `build` de la hoja y 5 de la franja a 0, y el medidor se repinta cada vez. La transición de `FrSheetRoute` usa `MediaQuery.paddingOf`, `viewPaddingOf` y `viewInsetsOf`: cambiar el formato de 24 h pasa de 3 `build` a 0, y la hoja se coloca igual con rellenos y teclado. Lo que se ve no cambia.

### Desviaciones

- Ninguna respecto al plan.

### Decisiones

- `OwnSharedAudioStrip` recibe `levels` (`ValueListenable<double>`) y `level` queda como getter del valor actual, para que `shared_audio_strip_test.dart` siga leyendo el nivel sin cambiarla.
- El `ValueNotifier` del nivel vive en el estado de `SharedAudioStrip` (ahora `ConsumerStatefulWidget`, con la misma API) y se alimenta con `ref.listenManual(..., fireImmediately: true)`.
- La prueba de la transición cuenta solo los `ListenableBuilder` entre la hoja y su `Navigator`, para no depender de otros del `MaterialApp`.

### Pendientes

- `shared_audio_strip.dart` pasa del aviso de tamaño (364 líneas de código; ya tenía 340); hay una propuesta de cómo dividirlo (P475).
- Medir en teléfonos reales la mejora (C13 de la épica).
