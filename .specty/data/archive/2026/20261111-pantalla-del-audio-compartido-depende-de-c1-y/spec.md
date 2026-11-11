---
kind: standard
epic: 20261111-compartir-el-audio-del-telefono-en-android
slice: C5
---

# Íconos y textos del audio compartido (`FrIcons.cast`, `music`, `stop` y `volOff` con los trazos del prototipo, sin sumarlos a `FrIcons.values`; variante `FrIconButtonVariant.muted` para el botón apagado que sigue abriendo la hoja; espacio `shareAudio` en slang es y en)

## Objetivo

Deja listos en el sistema de diseño y en slang las piezas que usará la pantalla del audio compartido (C7 y C8): los cuatro íconos del prototipo aprobado `docs/diseno/prototipo/compartir-audio.js`, el botón de ícono apagado que sigue respondiendo y todos los textos en español e inglés. Así C7 y C8 no tienen que tocar `lib/core` ni `lib/i18n`.

## Fuera de alcance

- Usar los íconos, el botón y los textos en pantalla: provider, hoja y franjas (C7); cabecera, isla, malla, PTT compacto y notificación (C8).
- Sumar los íconos nuevos a `FrIcons.values` (la lista de `components.js` que comprueba `fr_icons_test.dart`).
- Cambiar otros textos, íconos o variantes que ya existen.

## Supuestos

- A1: Los textos en español son los del prototipo (`compartir-audio.js`) y los de la spec de la épica (AC2 a AC17); en inglés siguen el tono de `strings_en.i18n.json` («frecu» queda igual).
- A2: C7 y C8 usan las claves tal como se nombran aquí; si les falta un texto, lo suman ellos.
  - impacto: alto
- A3: Las cantidades van en dos claves (`mineOne`, `mineMany`), como el resto de la app (`networkOne`, `networkMany`), sin plurales de slang.

## Criterios de aceptación

- AC17: CUANDO la app está en inglés ENTONCES los textos de la cabecera, la hoja, las franjas, la isla, el aviso y la malla salen en inglés. Ninguno está escrito directo en un widget.

## Diseño

- **Alcance del criterio.** Este corte deja los textos en slang en los dos idiomas y comprueba sus valores; que ningún widget los escriba directo lo comprueban C7 y C8 al usarlos.
- **Íconos (`lib/core/design/icons/fr_icons.dart`).** Cuatro `FrIconData` nuevos con los trazos de `compartir-audio.js` copiados tal cual, en la rejilla de 24:
  - `FrIcons.cast` («Compartir audio», transmitir): `M3.5 9V6.5a2 2 0 0 1 2-2h13a2 2 0 0 1 2 2v11a2 2 0 0 1-2 2H14`, `M3.5 12.5a7 7 0 0 1 7 7M3.5 16a3.5 3.5 0 0 1 3.5 3.5` y un punto relleno `FrIconCircle(3.9, 19.1, .6, filled: true)`.
  - `FrIcons.music` (quien comparte): `M9 18V5.5l11-2V16` y los círculos `(6.5, 18, 2.5)` y `(17.5, 16, 2.5)`.
  - `FrIcons.stop` («Detener»): `FrIconRect(6.5, 6.5, 11, 11, rx: 2.5)`.
  - `FrIcons.volOff` (silenciado): `M4 9.5h3.2L12 5.5v13l-4.8-4H4z` y `M16 9.5l5 5M21 9.5l-5 5`.
  - No entran en `FrIcons.values`.
- **Botón apagado (`lib/core/design/widgets/fr_icon_button.dart`).** `FrIconButtonVariant.muted`: el fondo, el borde y el filo de `filled`, con el ícono en `tx3` (`.ibtn.sa-off` del prototipo). Con `onPressed` sigue respondiendo a opacidad 1 (no es el desactivado al 38 %). Servirá para el botón de la cabecera cuando otra persona comparte y para «Activar» en la franja ajena.
- **Textos (`lib/i18n/strings.i18n.json` y `strings_en.i18n.json`).** Espacio nuevo `shareAudio`, para C7 y C8:

  | Clave | es | en |
  |---|---|---|
  | `button` | Compartir audio | Share audio |
  | `stop` | Detener | Stop |
  | `failed` | No se pudo compartir el audio | Couldn't share the audio |
  | `started` | $name empezó a compartir audio | $name started sharing audio |
  | `sheet.kicker` | Para toda la frecu | For the whole frecu |
  | `sheet.title` | Compartir audio | Share audio |
  | `sheet.message` | Tu grupo oye lo que suena en tu teléfono, como el navegador o un video. Tu voz sigue igual, con el botón. | Your group hears what plays on your phone, like the browser or a video. Your voice stays the same, with the button. |
  | `sheet.shared` | Navegador, videos, juegos y la mayoría de apps | Browser, videos, games and most apps |
  | `sheet.blocked` | Apps que lo bloquean, como Spotify o Netflix: llegan en silencio | Apps that block it, like Spotify or Netflix, arrive silent |
  | `sheet.notShared` | Llamadas, notificaciones y las voces de la frecu | Calls, notifications and the voices of the frecu |
  | `sheet.start` | Compartir audio | Share audio |
  | `sheet.permission` | Android te pedirá permiso cada vez | Android will ask for permission every time |
  | `sheet.busyTitle` | $name ya está compartiendo audio. | $name is already sharing audio. |
  | `sheet.busyMessage` | Cuando termine podrás compartir el tuyo. | When they're done, you can share yours. |
  | `strip.mine` | Compartes el audio | You're sharing audio |
  | `strip.mineOne` | $time · 1 persona | $time · 1 person |
  | `strip.mineMany` | $time · $count personas | $time · $count people |
  | `strip.ducked` | Baja mientras alguien habla | Lowered while someone talks |
  | `strip.theirs` | Audio de $name | $name's audio |
  | `strip.volume` | Volumen del audio de $name | Volume of $name's audio |
  | `strip.mute` | Silenciar | Mute |
  | `strip.unmute` | Activar | Unmute |
  | `island.mine` | Compartes audio · $time | Sharing audio · $time |
  | `island.theirs` | $name comparte audio | $name is sharing audio |
  | `mesh.mine` | Tú · compartes audio | You · sharing audio |
  | `mesh.theirs` | Comparte audio | Sharing audio |

  - Uso previsto: cabecera `button`; hoja `sheet.*` y `failed`; aviso al empezar `started`; franja propia `strip.mine`, `strip.mineOne` o `strip.mineMany`, `strip.ducked` y `stop`; franja ajena `strip.theirs`, `strip.volume`, `strip.mute` y `strip.unmute`; isla y subtítulo de la notificación `island.*`; botón de la notificación `stop`; malla `mesh.*`.
  - Ningún texto dice «solo en Android» ni «only on Android».
  - `strings*.g.dart` se regeneran con `dart run slang`.

## Archivos

- modificar lib/core/design/icons/fr_icons.dart — íconos `cast`, `music`, `stop` y `volOff`.
- modificar lib/core/design/widgets/fr_icon_button.dart — variante `muted`.
- crear test/core/design/share_audio_icons_test.dart — trazos de los íconos nuevos, fuera de `values`, y el botón apagado que responde.
- modificar lib/i18n/strings.i18n.json — espacio `shareAudio` en español.
- modificar lib/i18n/strings_en.i18n.json — espacio `shareAudio` en inglés.
- modificar lib/i18n/strings.g.dart — generado por slang.
- modificar lib/i18n/strings_es.g.dart — generado por slang.
- modificar lib/i18n/strings_en.g.dart — generado por slang.
- crear test/i18n/share_audio_strings_test.dart — textos `shareAudio` en español y en inglés (AC17).

## Tareas

- [x] T1: Íconos `cast`, `music`, `stop` y `volOff` y botón apagado
  - files: lib/core/design/icons/fr_icons.dart, lib/core/design/widgets/fr_icon_button.dart, test/core/design/share_audio_icons_test.dart
  - ac: AC17
  - verify: flutter test test/core/design
- [x] T2: Textos `shareAudio` en español y en inglés
  - files: lib/i18n/strings.i18n.json, lib/i18n/strings_en.i18n.json, lib/i18n/strings.g.dart, lib/i18n/strings_es.g.dart, lib/i18n/strings_en.g.dart, test/i18n/share_audio_strings_test.dart
  - ac: AC17
  - verify: flutter test test/i18n test/core/design

## Riesgos

- R1: Si C7 o C8 necesitan otro texto o cambian una clave, tienen que tocar `lib/i18n` (A2). Mitigación: la tabla cubre todos los textos del prototipo y de los criterios de la épica, con su uso previsto.

## Cierre

### Resumen

Piezas del audio compartido listas para C7 y C8, sin uso en pantalla todavía. `FrIcons.cast`, `music`, `stop` y `volOff` con los trazos de `compartir-audio.js`, fuera de `FrIcons.values`. `FrIconButtonVariant.muted` dibuja el ícono en `tx3` a opacidad plena y sigue respondiendo. El espacio `shareAudio` de slang en español y en inglés tiene 26 textos: `button`, `stop`, `failed`, `started`, `sheet.{kicker, title, message, shared, blocked, notShared, start, permission, busyTitle, busyMessage}`, `strip.{mine, mineOne, mineMany, ducked, theirs, volume, mute, unmute}`, `island.{mine, theirs}` y `mesh.{mine, theirs}`. Pruebas: `share_audio_icons_test.dart` y `share_audio_strings_test.dart`.

### Desviaciones

- La primera versión de la spec abarcaba toda la pantalla y `propose` la rechazó (4 módulos, XL). La épica se ajustó (revisión 3): este corte quedó en íconos y textos, y la pantalla pasó a C7 (provider, hoja y franjas) y C8 (pantalla de la frecu y notificación).
- El color del ícono de `FrIconButton` pasó a un método `_foreground` para que `_body` no supere las 50 líneas.

### Decisiones

- Los JSON de slang se editaron añadiendo el bloque al final, sin reformatear el resto del archivo.
- La prueba de textos carga el inglés una vez con `setLocale` (es diferido) antes de usar `setLocaleSync`.
- Las cantidades van en `mineOne` y `mineMany` (como `networkOne` y `networkMany`), sin plurales de slang.

### Pendientes

- C7 y C8 usan estas claves e íconos; si les falta un texto, lo suman ellos en `lib/i18n`.
