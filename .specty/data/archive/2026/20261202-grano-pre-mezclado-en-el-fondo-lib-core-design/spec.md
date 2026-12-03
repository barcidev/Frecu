---
kind: standard
epic: 20261202-fluidez-60-fps-y-fallos
slice: C3
---

# Grano pre-mezclado en el fondo (`lib/core/design/widgets/fr_scaffold.dart` y su prueba)

## Objetivo

El fondo de Portadora (`FrBackdrop`) deja de fundir el grano en `BlendMode.overlay` con un `colorFilter` sobre toda la pantalla en cada frame, una mezcla avanzada que en Impeller obliga a leer lo que hay debajo. El grano se funde una vez sobre el fondo de cada tema en un mosaico opaco que se pinta con `srcOver`, y la pantalla se ve igual.

## Fuera de alcance

- La retícula de puntos y su forma de pintarse.
- Otras mezclas o desenfoques por frame (onda, QR, hojas): son otros cortes de la épica.
- Cambiar el aspecto del grano, su opacidad (4,5 %) o su mosaico de ruido.

## Supuestos

- A1: La alfa máxima del grano es 131/255 × 0,045 ≈ 0,0231. El `overlay` blanco sube cada canal del fondo como mucho α·d en oscuro (`#060708`: 0,18/255) y α·(1 − d) en claro (`#EEF0EC`: 0,44/255), así que redondea al mismo valor de 8 bits. Medido en `flutter test`, el mosaico fundido sale uniforme (6, 7, 8) en oscuro y (238, 240, 236) en claro.
  - impacto: alto
- A2: En tema claro, sobre los puntos de la retícula (canales ~223–227), el grano anterior subía hasta ~0,74/255 y movía en 1/255 algunos canales. Ahora la retícula va encima del mosaico y esos canales quedan sin grano. La diferencia no se ve.
- A3: Impeller no guarda en caché el raster de un `RepaintBoundary`: la imagen del fondo se vuelve a componer en cada frame, y la mezcla `overlay` se pagaba en cada uno.

## Criterios de aceptación

- AC3: CUANDO se pinta una pantalla con grano (`FrBackdrop`) ENTONCES no se usa `BlendMode.overlay` ni `colorFilter` en cada frame (mosaico pre-mezclado sobre el fondo, pintado con `srcOver`), y los píxeles quedan iguales en 8 bits que con la mezcla anterior en tema oscuro y claro. Solo los puntos de la retícula pueden diferir en 1/255, porque la mezcla anterior los aclaraba menos de un nivel (prueba que compara imágenes).

## Diseño

- `FrGrain.on(ground)`: mosaico opaco de 128 × 128 px con `ground` y, encima, `FrGrain.tile` con la mezcla de antes (`ColorFilter` blanco al `FrBackdrop.grainOpacity` en `modulate` y `BlendMode.overlay`). Se renderiza una sola vez por color con `toImageSync`. Se guardan los últimos 4 colores: los dos temas y algunos pasos de la transición de tema, que interpola `bg0`.
- `_BackdropPainter`: con grano, pinta un `drawRect` con `ImageShader(FrGrain.on(ground), repeated)`, en `srcOver` y sin `colorFilter`. Reemplaza al rectángulo de `ground` y al grano en `overlay`, y la retícula se pinta encima. Sin grano, como hoy, pinta solo la retícula.
- `FrGrain.tile` (la máscara blanca) se mantiene: de ella sale el mosaico fundido y la usa la prueba como referencia.
- Prueba: un pintor de referencia, copia del de develop (fondo, retícula y grano en `overlay`), se renderiza con `toImage` en 800 × 600 y se compara byte a byte con la imagen del `RepaintBoundary` de `FrBackdrop`, en los dos temas. Fuera de la retícula deben coincidir exactamente y sobre ella diferir como mucho en 1/255. Además, ninguna llamada de pintura de `FrBackdrop` lleva `BlendMode.overlay` ni `colorFilter`.

## Archivos

- modificar lib/core/design/widgets/fr_scaffold.dart — mosaico del grano fundido por color de fondo y pintor en `srcOver` sin `colorFilter`
- crear test/core/design/widgets/fr_backdrop_grain_test.dart — prueba de AC3: imágenes iguales a la mezcla anterior y llamadas sin `overlay` ni `colorFilter`
- modificar test/core/design/widgets/fr_details_test.dart — P135 comprueba el grano al 4,5 % ya fundido en su mosaico, sin `overlay` por frame

## Tareas

- [x] T1: Grano fundido una vez sobre el fondo, con su prueba de imágenes
  - files: lib/core/design/widgets/fr_scaffold.dart, test/core/design/widgets/fr_backdrop_grain_test.dart, test/core/design/widgets/fr_details_test.dart
  - ac: AC3
  - verify: flutter test test/core/design/widgets/

## Riesgos

- R1: En la transición de tema `bg0` cambia en cada frame y se crea un mosaico por color. Mitigación: la caché guarda 4 colores y un `toImageSync` de 128 px es barato; la transición dura 200 ms.

## Cierre

### Resumen

`FrBackdrop` ya no funde el grano en `BlendMode.overlay` con `colorFilter` en cada frame. `FrGrain.on(ground)` hornea una vez por color de fondo, con `toImageSync`, un mosaico translúcido de 128 px con lo que el blanco al 4,5 % en `overlay` le suma a ese fondo: por canal, el doble del fondo si es oscuro y blanco si es claro, con la alfa del grano. El pintor lo dibuja con `srcOver` y sin filtros, después de `bg0` y de la retícula. La prueba nueva `fr_backdrop_grain_test.dart` renderiza con `toImage` el pintor de develop y el nuevo en 800 × 600, en los dos temas. Fuera de la retícula coinciden byte a byte, sobre ella difieren como mucho en 1/255, y ninguna llamada usa `overlay` ni `colorFilter`. `flutter test test/core/design/widgets/` pasa (127 pruebas) y `flutter analyze` no da avisos.

### Desviaciones

- El mosaico no es opaco ni va debajo de la retícula, como decía el Diseño. La prueba AC1 que ya existía en `fr_scaffold_test.dart` exige pintar el grano después de la retícula, así que es una capa translúcida encima, en el mismo orden que antes. A2 deja de aplicar: los puntos conservan el grano. Con un experimento en 390 × 844, el tema oscuro sale idéntico y el claro difiere en 56 canales, todos a 1/255 y sobre puntos de la retícula, por el redondeo de Skia (con el mosaico opaco eran 487).
- La mezcla `overlay` ya no se ejecuta ni una vez: el mosaico se obtiene con un `ColorFilter` `modulate` del color equivalente sobre la máscara blanca.

### Decisiones

- El grano en `overlay` blanco equivale a `srcOver` del color B(fondo) = 2·fondo (canal ≤ 0,5) o blanco (canal > 0,5), con la misma alfa. Es exacto sobre el fondo y, en tema claro, también sobre la retícula.
- Caché de los 4 últimos fondos (`LinkedHashMap`, se descarta el más antiguo), porque la transición de tema interpola `bg0` en cada frame.
- Se mantienen el rectángulo de `bg0` en la capa, para que sea autónoma, y `FrGrain.tile`, la máscara de la que sale el mosaico y la referencia de la prueba.
- P135 de `fr_details_test.dart` pasa a comprobar el mosaico en `srcOver` sin filtro, como preveía la spec.

### Pendientes

- Ninguno propio. La medición de raster y la revisión visual en el SM-S948B corresponden al corte C13 de la épica.
