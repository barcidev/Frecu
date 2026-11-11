---
kind: standard
epic: 20261111-compartir-el-audio-del-telefono-en-android
slice: C7
---

# Provider, hoja y franjas del audio compartido, depende de C4 y C5 (`SharedAudio` de presentación con `keepAlive`, escuchado al entrar a la frecu; `shareAudioAvailableProvider` que solo crea el repositorio en Android o iOS; `SharedAudioClock` para «mm:ss»; `share_audio_sheet.dart` y `shared_audio_strip.dart` propia y ajena, con sus pruebas)

## Objetivo

Deja lista la presentación del audio compartido que C8 monta en la pantalla de la frecu: el estado de quién comparte, su nivel, el tiempo y quiénes lo oyen; la hoja «Compartir audio» (libre u ocupada) y las franjas propia y ajena del prototipo aprobado `docs/diseno/prototipo/compartir-audio.js`. El estado vive desde que se entra a la frecu (P221), para no perderse el `share_audio` ni la oferta de quien ya comparte.

## Fuera de alcance

- Montar la hoja y la franja en la frecu: cuarto botón de la cabecera, `RoomPage`, aviso «<Nombre> empezó a compartir audio», PTT al 76 %, malla, isla y notificación (C8).
- Decidir cuándo baja el audio mientras alguien habla: lo hace el repositorio (C4). La franja solo recibe `ducked` para mostrarlo.
- Cambiar el repositorio, el canal nativo, los íconos o los textos de C4 y C5.

## Supuestos

- A1: `shareAudioAvailableProvider` es `Platform.isAndroid || Platform.isIOS`, como `localHotspotAvailable`. En las pruebas (macOS) es falso, así que `SharedAudio` no crea el repositorio ni abre el canal `frecu/share_audio`; las pruebas que lo necesiten lo sobreescriben.
  - impacto: alto
- A2: El nombre y el color de quien comparte los da C8 con `nameOf` y `colorOf`, como ya los calcula `RoomPage` para la isla y la malla. Así la hoja y las franjas no leen la frecu.
- A3: Mover el deslizador con el audio silenciado lo activa con ese volumen.
- A4: Con 0 personas que lo oyen, la franja propia dice «00:05 · 0 personas» (`mineMany`).

## Criterios de aceptación

- AC3: CUANDO se abre la hoja «Compartir audio» y nadie comparte ENTONCES dice qué se comparte (navegador, videos, juegos y la mayoría de apps) y qué no (apps que lo bloquean, como Spotify o Netflix, llegan en silencio; llamadas, notificaciones y las voces de la frecu), y lleva el botón «Compartir audio» y debajo «Android te pedirá permiso cada vez». Ningún texto dice «solo en Android». CUANDO se toca el botón ENTONCES se llama a `start()` del repositorio; si se acepta, la hoja se cierra; si se cancela el permiso, la hoja sigue abierta sin aviso; si falla, la hoja muestra «No se pudo compartir el audio».
- AC4: CUANDO otra persona ya comparte ENTONCES la hoja dice «<Nombre> ya está compartiendo audio. Cuando termine podrás compartir el tuyo.» y el botón «Compartir audio» está desactivado.
- AC9: CUANDO este teléfono comparte ENTONCES la franja propia muestra su nivel, «Compartes el audio», el tiempo «mm:ss» desde que empezó y las personas que lo oyen («01:12 · 4 personas», o «… · 1 persona»), y el botón «Detener», que llama a `stop()`. Con `ducked` dice «Baja mientras alguien habla». `SharedAudioClock` da el «mm:ss» que también usarán la isla y la notificación.
- AC10: CUANDO otra persona comparte ENTONCES la franja ajena muestra su firma, «Audio de <Nombre>», un deslizador de volumen y el botón de silenciar. CUANDO nadie comparte ENTONCES no hay franja.
- AC11: CUANDO quien escucha mueve el volumen o toca silenciar ENTONCES solo se llama a `setVolume` o `setMuted` del repositorio. Con el audio silenciado el deslizador marca 0 y el botón dice «Activar».
- AC19: CUANDO se lee `sharedAudioProvider` (C8 lo hará al entrar a la frecu) en Android o iOS ENTONCES escucha al repositorio desde ya y refleja quién comparte, el nivel, las personas y si el teléfono puede compartir. CUANDO no es Android ni iOS ENTONCES no crea el repositorio.

## Diseño

- **Provider (`presentation/providers/share_audio_provider.dart`).**
  - `shareAudioAvailableProvider` (`keepAlive`, `bool`): `Platform.isAndroid || Platform.isIOS`.
  - `SharedAudioState` (freezed): `supported` (este teléfono puede compartir, de `isSupported()`), `share` (`AudioShare?`), `level` (0..1, captura propia), `listeners`, `volume` (1 por defecto), `muted`, `starting`; con `mine` y `theirs` (el `AudioShare` de otra persona o nulo).
  - `SharedAudio` (`@Riverpod(keepAlive: true)` `Notifier<SharedAudioState>`): si no está disponible devuelve el estado vacío sin leer el repositorio; si lo está, escucha `watchShare`, `watchLevel` y `watchListeners` y pregunta `isSupported()` (un error cuenta como no admitido). Acciones: `start()` → `ShareAudioOutcome` (`started`, `cancelled` con `Failure.permissionDenied`, `busy` con `Failure.audio('busy')`, `failed` con lo demás), `stop()`, `setVolume(v)` (si estaba silenciado lo activa) y `toggleMuted()`.
- **Reloj (`presentation/widgets/shared_audio_clock.dart`).** `SharedAudioClock.format(Duration)` → «mm:ss» (minutos sin tope, nunca negativo). El widget `SharedAudioClock(startedAt:, builder:, now:)` reconstruye cada segundo con el texto.
- **Hoja (`presentation/widgets/share_audio_sheet.dart`).** `ShareAudioSheet.show(context, nameOf:)` abre un `FrSheet` con `RoomSheetHeader` (kicker, título, mensaje y cerrar), la lista con `FrIcons.check` en la señal y `FrIcons.close` en `tx3`, y:
  - libre: `FrButton.drawn` «Compartir audio» con `FrIcons.cast` (cargando mientras `starting`) y «Android te pedirá permiso cada vez» en `labelS`;
  - ocupada: `FrBanner.drawn` informativo con `FrIcons.music`, `busyTitle` y `busyMessage`, y el botón sin `onPressed`;
  - si `start()` falla: `FrBanner.drawn` de alerta con `failed`.
- **Franjas (`presentation/widgets/shared_audio_strip.dart`).**
  - `SharedAudioStrip({nameOf, colorOf, ducked})`, `ConsumerWidget` para C8: nada sin audio compartido, la propia si `mine`, la ajena si no.
  - `OwnSharedAudioStrip({level, startedAt, listeners, ducked, onStop})`: `.sa-strip.mine` (lavado y borde de la señal, radio 18, alto mínimo 56), barras del nivel (18 barras en 46 × 28 con `FrLoop`, bajas y al 50 % con `ducked`), textos y `FrButton.drawn` secundario pequeño «Detener» con `FrIcons.stop`.
  - `PeerSharedAudioStrip({name, color, volume, muted, ducked, onVolume, onToggleMute})`: `.sa-strip` (`bg1`, borde `line2`), `SignalSignature` de 30 px en `speak` (o `idle` silenciado), «Audio de <Nombre>», `Slider` con pista de 4 px (`line2`, relleno del color de la persona) y perilla de 14 px en `tx1`, con la etiqueta accesible `strip.volume`; botón `FrIconButton.drawn` compacto con `FrIcons.speaker` «Silenciar» o `FrIcons.volOff` en `muted` «Activar».
- **API para C8.** Leer `sharedAudioProvider` en `RoomPage.initState`; cabecera: botón si `state.supported`, apagado (`FrIconButtonVariant.muted`) si `state.theirs != null`, y `ShareAudioSheet.show`; franja: `SharedAudioStrip` entre la malla y los controles; isla y notificación: `SharedAudioClock`.

## Archivos

- crear lib/features/share_audio/presentation/providers/share_audio_provider.dart — `shareAudioAvailableProvider`, `SharedAudioState`, `ShareAudioOutcome` y `SharedAudio`.
- crear lib/features/share_audio/presentation/providers/share_audio_provider.g.dart — generado por riverpod.
- crear lib/features/share_audio/presentation/providers/share_audio_provider.freezed.dart — generado por freezed.
- crear lib/features/share_audio/presentation/widgets/shared_audio_clock.dart — «mm:ss» y su widget que avanza cada segundo.
- crear lib/features/share_audio/presentation/widgets/share_audio_sheet.dart — hoja «Compartir audio» libre, ocupada y con fallo.
- crear lib/features/share_audio/presentation/widgets/shared_audio_strip.dart — franjas propia y ajena y su envoltura con el provider.
- crear test/features/share_audio/presentation/share_audio_fake_repository.dart — repositorio falso para las pruebas de presentación.
- crear test/features/share_audio/presentation/shared_audio_provider_test.dart — provider y reloj (AC9, AC11, AC19).
- crear test/features/share_audio/presentation/share_audio_sheet_test.dart — hoja (AC3, AC4).
- crear test/features/share_audio/presentation/shared_audio_strip_test.dart — franjas (AC9, AC10, AC11).

## Tareas

- [x] T1: Provider `SharedAudio`, disponibilidad y reloj «mm:ss»
  - files: lib/features/share_audio/presentation/providers/share_audio_provider.dart, lib/features/share_audio/presentation/providers/share_audio_provider.g.dart, lib/features/share_audio/presentation/providers/share_audio_provider.freezed.dart, lib/features/share_audio/presentation/widgets/shared_audio_clock.dart, test/features/share_audio/presentation/share_audio_fake_repository.dart, test/features/share_audio/presentation/shared_audio_provider_test.dart
  - ac: AC9, AC11, AC19
  - verify: flutter test test/features/share_audio
- [x] T2: Hoja «Compartir audio» libre, ocupada y con fallo
  - files: lib/features/share_audio/presentation/widgets/share_audio_sheet.dart, test/features/share_audio/presentation/share_audio_sheet_test.dart
  - ac: AC3, AC4
  - verify: flutter test test/features/share_audio
- [x] T3: Franjas propia y ajena del audio compartido
  - files: lib/features/share_audio/presentation/widgets/shared_audio_strip.dart, test/features/share_audio/presentation/shared_audio_strip_test.dart
  - ac: AC9, AC10, AC11
  - verify: flutter test test/features/share_audio

## Riesgos

- R1: Las barras y la firma animan con `FrLoop`: con `pumpAndSettle` las pruebas no terminarían. Mitigación: las pruebas de las franjas desactivan las animaciones (`disableAnimations`) o usan `pump`.
- R2: C8 depende de esta API (`sharedAudioProvider`, `ShareAudioSheet.show`, `SharedAudioStrip`, `SharedAudioClock`). Si cambia, C8 debe ajustarse; queda descrita en Diseño.

## Cierre

### Resumen

- `share_audio_provider.dart`: `shareAudioAvailableProvider` (Android o iOS), `SharedAudioState` (freezed, con `mine`, `theirs` y `shownVolume`), `ShareAudioOutcome` y `SharedAudio` (`keepAlive`), que escucha al repositorio desde que se lee y no lo crea fuera de Android e iOS.
- `SharedAudioClock`: `format(Duration)` en «mm:ss» y el widget que avanza cada segundo.
- `ShareAudioSheet.show(context, nameOf:)`: hoja libre, ocupada (banner con el nombre y botón desactivado) y con fallo.
- `SharedAudioStrip(nameOf:, colorOf:, ducked:)` con `OwnSharedAudioStrip` y `PeerSharedAudioStrip`.
- Pruebas en `test/features/share_audio/presentation/` con un repositorio falso, sin canal nativo.

### Desviaciones

- La hoja, si este teléfono ya comparte, ofrece «Detener» en lugar de «Compartir audio» (cubierto por una prueba de AC9).
- El aviso de fallo usa `FrIcons.cast` en el banner de alerta.

### Decisiones

- El nombre y el color de quien comparte los da C8 (`nameOf`, `colorOf`): la hoja y las franjas no leen la frecu.
- `ducked` lo pasa C8 a la franja; el provider no repite la regla de la bajada del repositorio.
- Mover el deslizador con el audio silenciado lo activa (A3).
- `shared_audio_strip.dart` queda en 340 líneas: las dos franjas comparten caja, texto, deslizador y barras; no se parte.

### Pendientes

- C8: leer `sharedAudioProvider` en `RoomPage.initState` (P221), mostrar el botón con `state.supported` y apagado con `state.theirs`, abrir `ShareAudioSheet.show`, poner `SharedAudioStrip` con `ducked`, y usar `SharedAudioClock` en la isla y la notificación.
- Ver la hoja y las franjas en teléfonos reales.
