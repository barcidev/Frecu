---
kind: standard
epic: 20261202-fluidez-60-fps-y-fallos
slice: C4
---

# Menos reconstrucciones en la sala y la intro (`mic_control_section.dart`, `lib/app/intro/frecu_intro.dart`; sus pruebas; el sintonizador en pausa, revisado)

## Objetivo

Que la sala y la intro vayan más fluidas sin cambiar lo que se ve: las barras de la pastilla de ruta (que hoy reconstruyen tres `Container` en cada tic mientras alguien habla) y la portadora de la intro (que reconstruye su `LayoutBuilder` y su `Stack` en cada cuadro durante 3,9 s) pasan a repintarse con su bucle detrás de un `RepaintBoundary`, sin reconstruir widgets.

## Fuera de alcance

- Cambiar el aspecto o las animaciones de Portadora: solo cuándo se reconstruye o repinta, no qué se pinta.
- La hoja «Compartir audio» y la franja del audio compartido con `select` (`share_audio_sheet.dart`, `shared_audio_strip.dart`) y el `MediaQuery` por aspecto en `fr_sheet.dart`: Specty limita un corte a 2 módulos, así que van a un corte nuevo de la épica.
- Detener el sintonizador del inicio en pausa (`lobby_tuner.dart`): se confirmó que sigue animando bajo la opacidad de 0,35, pero lo que se ve se mueve (la aguja barre y el piso de ruido ondula), igual que en el prototipo (`screens.js`, `kind === 'nonet'`, que solo baja la opacidad). Pararlo cambiaría el aspecto; queda anotado en la memoria de Specty para que la persona decida.
- El resto de hallazgos de la épica (otros cortes).

## Supuestos

- A1: «Contar los `build`» se hace como en `room_rebuilds_test.dart`: `debugOnRebuildDirtyWidget` anota cada elemento que se reconstruye, y `debugOnProfilePaint` cada objeto que se pinta.
- A2: Un `CustomPainter` con `repaint:` el tiempo de `FrLoop` (o la animación de la intro) se repinta en cada tic sin reconstruir widgets; envuelto en `RepaintBoundary`, su repintado no arrastra a lo que lo rodea.
  - impacto: alto
- A3: Un `RRect` de radio 2 sobre una barra de 3 px de ancho se pinta igual que el `Container` con `BorderRadius.circular(2)` de hoy (ambos recortan el radio a la mitad del ancho).
- A4: En la intro, la marca («frecu» y el lema) cambia solo entre 2,08 y 2,704 s y el pie solo entre 2,6 y 3,12 s; fuera de esos tramos lo único que se mueve es la portadora y su dial.

## Criterios de aceptación

- AC1: CUANDO alguien habla y la pastilla de ruta anima sus tres barras ENTONCES ningún widget se reconstruye con cada tic (prueba que cuenta los `build`) y las barras se repintan con el bucle detrás de su propio `RepaintBoundary`; en reposo (en `tx4`) o con movimiento reducido (en la señal) quedan quietas al 30 % de sus 14 px, como hoy.
- AC2: CUANDO la intro avanza fuera de los tramos en que aparecen la marca y el pie ENTONCES no se reconstruye ningún widget de la intro (prueba que cuenta los `build`) y la portadora, detrás de su `RepaintBoundary`, se repinta en cada cuadro; la marca y el pie siguen ocultos antes de su tramo y del todo visibles después, y con movimiento reducido todo queda en el último cuadro sin reconstruirse ni repintarse.

## Diseño

- `_RouteBars` (`mic_control_section.dart`): un `CustomPaint` de 13 × 14 con un `_RouteBarsPainter` que pinta las tres barras (3 px de ancho, 2 px de separación, radio 2, apoyadas abajo) con los mismos altos de hoy. Animadas: `RepaintBoundary` → `FrLoop` → `CustomPaint` con `repaint: seconds`. Quietas: el mismo pintor sin tiempo, al 30 %. `AudioRoutePill` le da la clave `audio_route_bars`.
- `FrecuIntro` (`frecu_intro.dart`): el `LayoutBuilder` y el `Stack` se construyen una vez (sin `AnimatedBuilder` por cuadro). La portadora es `RepaintBoundary` → `CustomPaint(_IntroPainter(seconds: animación, …))` con `repaint:` la animación (con `still`, una `AlwaysStoppedAnimation` en `stillAt`); el `MaskFilter.blur(9)` queda igual. La marca recibe su avance como animación derivada (`seconds.drive`) y solo hace `setState` cuando ese avance cambia; el pie usa un `FadeTransition` con la suya. Los tramos, curvas, desplazamiento y desenfoque de la marca no cambian.
- Sintonizador en pausa: sin cambios (ver Fuera de alcance).

## Archivos

- modificar lib/features/room/presentation/widgets/mic_control_section.dart — barras de la pastilla de ruta con pintor y `RepaintBoundary`
- modificar lib/app/intro/frecu_intro.dart — portadora con `repaint:` y `RepaintBoundary`; marca y pie sin reconstruir el `Stack` en cada cuadro
- crear test/features/room/presentation/audio_route_bars_test.dart — conteo de `build` y repintado de las barras, y su aspecto quieto
- crear test/app/intro_rebuilds_test.dart — conteo de `build` y repintado de la intro, y tramos de la marca y el pie

## Tareas

- [ ] T1: Barras de la pastilla de ruta pintadas sin reconstruir
  - files: lib/features/room/presentation/widgets/mic_control_section.dart, test/features/room/presentation/audio_route_bars_test.dart
  - ac: AC1
  - verify: flutter test test/features/room/presentation/audio_route_bars_test.dart test/features/room/presentation/room_sheets_test.dart
- [ ] T2: Intro con la portadora repintada por su animación
  - files: lib/app/intro/frecu_intro.dart, test/app/intro_rebuilds_test.dart
  - ac: AC2
  - verify: flutter test test/app/intro_test.dart test/app/intro_rebuilds_test.dart

## Riesgos

- R1: Las barras o la intro podrían verse distintas al pasar a pintores — las pruebas comprueban los altos y colores de las barras quietas y los tramos de la marca y el pie, y las de `intro_test.dart` y `room_sheets_test.dart` siguen verdes.
- R2: La marca de la intro podría quedarse a medias si su animación derivada cambia al reconstruirse la intro — el estado de la marca cambia de animación en `didUpdateWidget` y toma su valor actual.
