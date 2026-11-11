---
kind: standard
epic: 20261111-compartir-el-audio-del-telefono-en-android
slice: C8
---

# Pantalla de la frecu con el audio compartido, depende de C1 y C7 (cuarto botón de la cabecera, `RoomPage` con la franja y el aviso, PTT al 76 %, «Comparte audio» en la malla, isla, notificación con «Detener» y su subtítulo; `share_audio_ui_test.dart` en `test/features/room/presentation/` y `room_notification_test.dart`)

## Objetivo

Monta en la pantalla de la frecu lo que C7 dejó listo, como en el prototipo aprobado `docs/diseno/prototipo/compartir-audio.html`: el cuarto botón «Compartir audio» de la cabecera en Android 10 o más, la franja entre la malla y los controles con el botón de hablar compactado al 76 %, el aviso «<Nombre> empezó a compartir audio», la línea bajo el nombre en la malla, la isla y la notificación con «Detener». La pantalla escucha el audio compartido desde que se entra a la frecu (P221).

## Fuera de alcance

- Cambiar la hoja, las franjas, el provider o el repositorio de C4 y C7, los íconos o los textos de C5.
- El botón «Detener» de la notificación en lo nativo: ya lo atiende `FrecuRoomService` (C3). Aquí solo se añade a la tarjeta.
- Mover la tarjeta de la nota (`RoomNoteChip`), que sigue abajo a la izquierda de la malla.
- Probar en teléfonos reales (queda como pendiente).

## Supuestos

- A1: En las pruebas (macOS) `shareAudioAvailableProvider` es falso, así que las pruebas ya aprobadas de la frecu no ven el cuarto botón, ni la franja, ni cambios en la malla, la isla o la notificación: no chocan. Revisadas `room_sheets_test.dart` (AC2 cuenta Mensajes, Invitar y Salir), `room_flow_test.dart` (tarjeta de la nota encima de `MicControlSection`), `talk_flow_test.dart`, `room_mesh_test.dart` y `room_notification_test.dart` (lista exacta de botones sin compartir). Las nuevas pruebas sobreescriben la disponibilidad y el repositorio con `FakeShareAudioRepository`.
  - impacto: alto
- A2: «Alguien habla» para `ducked` es lo mismo que usa el repositorio (C4): alguien en `speakingPeers` o la voz propia (`selfSpeaking`: PTT presionado o voz detectada en micrófono abierto).
- A3: El aviso «<Nombre> empezó a compartir audio» es un `FrToast` con la firma de quien comparte, a 178 px de arriba como en el prototipo (sobre la malla), y sale solo cuando comparte otra persona.
- A4: La línea de compartir en la malla reemplaza la leyenda tranquila (tú, anfitrión, distancia, por internet o ninguna). Hablar, al aire, silenciado, conectando, reconectando, señal débil, atrás y sin audio siguen mandando.
- A5: La isla y la notificación dicen lo del audio compartido en lugar de «En línea», «Esperando», «Micrófono abierto» o «Silenciado». Al aire, alguien habla, un evento pasajero, reconectar y la espera del anfitrión siguen mandando.
- A6: En la notificación «Detener» va antes de «Salir»: con cuatro botones, la vista compacta (tres) muestra micrófono, salida de audio y «Detener», y «Salir» queda en la vista expandida. Con el SOS, «Detener» va al final.
  - impacto: alto

## Criterios de aceptación

- AC2: CUANDO el teléfono admite compartir audio (`supported`) ENTONCES la cabecera lleva un cuarto botón «Compartir audio» con `FrIcons.cast` antes de Mensajes, Invitar y Salir, los cuatro de 40 px, y al tocarlo se abre la hoja «Compartir audio». El botón se ve encendido mientras este teléfono comparte y apagado (`FrIconButtonVariant.muted`) si comparte otra persona, y sigue abriendo la hoja. CUANDO no lo admite ENTONCES la cabecera lleva solo los tres de siempre.
- AC9: CUANDO este teléfono comparte ENTONCES la franja propia aparece entre la malla y los controles, la isla dice «Compartes audio · mm:ss» y la malla dice «Tú · compartes audio» bajo su nombre.
- AC10: CUANDO otra persona empieza a compartir ENTONCES aparece el aviso «<Nombre> empezó a compartir audio», la isla dice «<Nombre> comparte audio», la malla dice «Comparte audio» bajo su nombre y aparece la franja ajena «Audio de <Nombre>». La franja baja (`ducked`) mientras alguien habla.
- AC13: CUANDO hay una franja de audio compartido ENTONCES el núcleo PTT se dibuja al 76 % de su tamaño y la pantalla cabe sin desbordarse en 360 × 640 dp. CUANDO la franja desaparece ENTONCES el núcleo vuelve a su tamaño.
- AC16: CUANDO este teléfono comparte audio ENTONCES la notificación lleva el botón «Detener» (`stopShare`, ícono `stop`) y su subtítulo dice lo mismo que la isla («Compartes audio · mm:ss»). CUANDO comparte otra persona ENTONCES el subtítulo dice «<Nombre> comparte audio», sin «Detener». CUANDO nadie comparte ENTONCES la notificación no cambia.
- AC17: CUANDO la app está en inglés ENTONCES el botón, el aviso, la isla y la malla salen en inglés.
- AC19: CUANDO se entra a la frecu ENTONCES la pantalla lee `sharedAudioProvider` en `initState`, así que el audio compartido se escucha desde ya aunque no haya franja (P221).

## Diseño

- **Cabecera (`room_header.dart`).** `RoomHeader` gana `onShareAudio` (nulo si no se admite) y `shareAudio` (`HeaderShareAudio.idle`, `mine`, `theirs`). Con `onShareAudio`, el botón `share_audio_button` (`FrIcons.cast`, `t.shareAudio.button`) va primero, los cuatro `compact` (40 px) con espacio 4; `mine` lo pone `selected` y `theirs` en `FrIconButtonVariant.muted`. Sin él, los tres de siempre a 48 px con espacio 6.
- **`RoomPage`.**
  - `initState`: `ref.read(sharedAudioProvider)` (P221).
  - `nameOf(id)` y `colorOf(id)` salen de los participantes de la frecu y de `_colorOf` (el color de la malla).
  - La columna queda isla, cabecera, malla, `SharedAudioStrip(nameOf:, colorOf:, ducked:)` y controles. `ducked = voice.speakingPeers.isNotEmpty || voice.selfSpeaking`.
  - Escucha `sharedAudioProvider.select((s) => s.theirs?.sharerId)`: con un id nuevo muestra `showFrToast(FrToast.signature(name, color, message: t.shareAudio.started(name)))`, con `bottom` calculado para quedar a 178 px de arriba.
  - `MicControlSection(compact: share != null)`.
- **PTT (`mic_control_section.dart`).** `compact` envuelve el núcleo en `Align(heightFactor: 0.76, child: Transform.scale(scale: 0.76, …))`: ocupa y se ve al 76 %, y el toque sigue funcionando.
- **Malla (`room_mesh.dart`, `room_mesh_labels.dart`).** `RoomMesh` gana `sharingPeerId` y `sharingMine`. En la leyenda tranquila de esa persona (A4) va `t.shareAudio.mesh.mine` o `theirs` en la señal (`signalFg`), con `FrIcons.music` de 12 px delante (`MeshLabel.captionIcon`).
- **Isla (`room_talk.dart`, `status_island.dart`).** `RoomIslandShare.mine(time:)` y `.theirs(name:, color:)`, con `label`. `RoomStatusIsland` gana `share` (A5). La propia es `StatusIsland.sharing` (nuevo: `FrIcons.music` en la señal e identidad estable, para que el reloj no vuelva a animar la entrada cada segundo). La ajena, `StatusIsland.receiving` con la firma y el color de quien comparte. En `RoomPage`, la propia va dentro de `SharedAudioClock`.
- **Notificación (`room_notification.dart`).** `roomNotificationScene` gana `share` (`RoomIslandShare?`): subtítulo y brillo como la isla (A5) y, si es `mine`, el botón `RoomNotificationButton(stopShare, stop, t.shareAudio.stop)` antes de «Salir» (A6), también reconectando. `RoomNotification` sigue `sharedAudioProvider` y, mientras este teléfono comparte, refresca cada segundo para el «mm:ss».

## Archivos

- modificar lib/features/room/presentation/widgets/room_header.dart — cuarto botón «Compartir audio» y `HeaderShareAudio`.
- modificar lib/features/room/presentation/pages/room_page.dart — lee `sharedAudioProvider`, franja, aviso, PTT compacto, malla, isla y cabecera.
- modificar lib/features/room/presentation/widgets/mic_control_section.dart — `compact` al 76 %.
- modificar lib/features/room/presentation/widgets/room_mesh.dart — `sharingPeerId` y `sharingMine` en la leyenda.
- modificar lib/features/room/presentation/widgets/room_mesh_labels.dart — `captionIcon` de la leyenda.
- modificar lib/features/room/presentation/widgets/room_talk.dart — `RoomIslandShare` y `share` en la isla.
- modificar lib/core/design/widgets/status_island.dart — `StatusIsland.sharing`.
- modificar lib/features/room/presentation/pages/room_notification.dart — `share` en la escena, «Detener» y refresco del reloj.
- crear test/features/room/presentation/share_audio_ui_test.dart — cabecera, franja, aviso, PTT, malla e isla en `RoomPage` (AC2, AC9, AC10, AC13, AC17, AC19).
- modificar test/features/room/presentation/room_notification_test.dart — «Detener» y subtítulo con el audio compartido (AC16).

## Tareas

- [x] T1: Cabecera con «Compartir audio», franja, aviso y PTT al 76 % en `RoomPage`
  - files: lib/features/room/presentation/widgets/room_header.dart, lib/features/room/presentation/pages/room_page.dart, lib/features/room/presentation/widgets/mic_control_section.dart, test/features/room/presentation/share_audio_ui_test.dart
  - ac: AC2, AC9, AC10, AC13, AC17, AC19
  - verify: flutter test test/features/room/presentation/share_audio_ui_test.dart test/features/room/presentation/room_sheets_test.dart test/features/room/presentation/room_flow_test.dart
- [x] T2: «Comparte audio» bajo el nombre en la malla
  - files: lib/features/room/presentation/widgets/room_mesh.dart, lib/features/room/presentation/widgets/room_mesh_labels.dart, lib/features/room/presentation/pages/room_page.dart, test/features/room/presentation/share_audio_ui_test.dart
  - ac: AC9, AC10, AC17
  - verify: flutter test test/features/room/presentation/share_audio_ui_test.dart test/features/room/presentation/room_mesh_test.dart
- [x] T3: La isla dice quién comparte audio
  - files: lib/features/room/presentation/widgets/room_talk.dart, lib/core/design/widgets/status_island.dart, lib/features/room/presentation/pages/room_page.dart, test/features/room/presentation/share_audio_ui_test.dart
  - ac: AC9, AC10, AC17
  - verify: flutter test test/features/room/presentation/share_audio_ui_test.dart test/features/room/presentation/talk_flow_test.dart test/features/room/presentation/room_talk_test.dart
- [x] T4: Notificación con «Detener» y el subtítulo del audio compartido
  - files: lib/features/room/presentation/pages/room_notification.dart, test/features/room/presentation/room_notification_test.dart
  - ac: AC16
  - verify: flutter test test/features/room/presentation/room_notification_test.dart

## Riesgos

- R1: Las franjas y el núcleo animan sin fin: las pruebas usan `disableAnimations` y terminan con `pumpAndSettle` tras el aviso (2,6 s).
- R2: Con cuatro botones, «Salir» deja la vista compacta de la notificación (A6). Verificar en el Samsung que «Detener» se ve y que «Salir» sigue en la vista expandida.
- R3: Las pruebas de la frecu usan el puerto 47800: si una frecu sigue abierta en un simulador iOS, fallan sin que sea por este cambio.

## Cierre

### Resumen

- `RoomHeader`: cuarto botón `share_audio_button` (`FrIcons.cast`) primero, los cuatro de 40 px, con `HeaderShareAudio` (encendido si comparte este teléfono, `muted` si comparte otra persona); abre `ShareAudioSheet`.
- `RoomPage`: lee `sharedAudioProvider` en `initState` (P221), pone `SharedAudioStrip` entre la malla y los controles con `ducked` (alguien en `speakingPeers` o `selfSpeaking`), muestra el `FrToast` «<Nombre> empezó a compartir audio» a 178 px de arriba y compacta el PTT.
- `MicControlSection.compact`: el núcleo ocupa y se ve al 76 % (`Align(heightFactor)` + `Transform.scale`, siempre el mismo árbol para no perder su estado).
- Malla: `RoomMesh.sharingPeerId` y `MeshLabel.captionIcon`; «Tú · compartes audio» o «Comparte audio» con la nota en la señal, solo sobre las leyendas tranquilas.
- Isla: `RoomIslandShare` (`mine(time)`, `theirs(name, color)`, `label`, `shownIn`), `RoomStatusIsland.share` y `StatusIsland.sharing` (identidad estable para el reloj); la propia dentro de `SharedAudioClock`.
- Notificación: `roomNotificationScene(share:)` con el subtítulo de la isla y «Detener» (`stopShare`, `stop`) antes de «Salir» (al final con el SOS); `RoomNotification` sigue `sharedAudioProvider` y refresca cada segundo mientras comparte este teléfono.
- Pruebas: `share_audio_ui_test.dart` (16) y 6 nuevas en `room_notification_test.dart`; pasan las 1089 de `test/features/room`, `share_audio`, `lobby` y `test/core`.

### Desviaciones

- `RoomMesh` recibe solo `sharingPeerId` (sin `sharingMine`): quien comparte desde este teléfono se reconoce por `node.isMe`, y `RoomPage` pasa el id local.
- `RoomNotificationSos` y `RoomNotificationScene` pasan a `room_notification_scene.dart` (alcance S1), reexportado desde `room_notification.dart`, porque este pasaba de 500 líneas.
- La prueba de AC13 en 360 × 640 usa el audio propio: con la fuente de pruebas (Ahem) el aviso de `FrToast` de otra persona desborda 128 px, algo que con la fuente real no pasa.

### Decisiones

- El aviso de inicio es un `FrToast.signature` y solo sale cuando comparte otra persona (A3).
- La isla y la notificación muestran el audio compartido solo en las fases tranquilas; al aire, quien habla, eventos, reconexión y espera del anfitrión mandan (A5). La ajena usa `StatusIsland.receiving` con el color de quien comparte; la notificación toma ese color de brillo.
- «Detener» va antes de «Salir», así la vista compacta (tres botones) muestra micrófono, salida de audio y «Detener» (A6).

### Pendientes

- Probar en teléfonos reales: cuarto botón, franja, PTT compacto en 360 × 640, aviso, isla y «Detener» en la notificación (vista compacta y expandida, R2).
- `FrToast` no recorta el texto: un nombre largo en el aviso de inicio podría desbordar en un teléfono angosto.
