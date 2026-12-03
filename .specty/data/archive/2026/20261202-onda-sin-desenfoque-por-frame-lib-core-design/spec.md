---
kind: standard
epic: 20261202-fluidez-60-fps-y-fallos
slice: C1
---

# Onda sin desenfoque por frame (`lib/core/design/motion/fr_transitions.dart` y su prueba en `test/core/design/motion/`)

## Objetivo

La onda (inicio, Crear frecu, Escanear, la frecu) deja de desenfocar en cada frame dos círculos del tamaño de la pantalla, que es lo que hace que el 36–39 % de sus frames pasen de 16 ms. Su halo se pinta con un degradado radial que sigue el mismo perfil, y se ve igual.

## Fuera de alcance

- Cambiar duraciones, curvas, colores o el aspecto de la onda.
- El brillo de entrada (`_BrightnessPainter`, `colorDodge` a pantalla completa): no se puede medir desde aquí y no hay alternativa sin mezcla avanzada que dé los mismos píxeles. Queda igual, y su costo se mide en C13 (anotado en la memoria de Specty).
- El aro nítido de 1,5 px y el recorte circular (`ClipPath` antialias).
- Las demás transiciones (deslizar, fundido con `ImageFiltered`, expansión).
- Medir en el teléfono: lo hace C13.

## Supuestos

- A1: `flutter test` pinta con Skia en CPU. La prueba compara el pintor nuevo con el de develop, copiado en la prueba como referencia. En el teléfono (Impeller) el desenfoque de develop es otra implementación, y allí se juzga en C13.
- A2: Un trazo circular desenfocado es la convolución 2D del anillo [r0 − w/2, r0 + w/2] con la gaussiana de σ. La fórmula 1D con `erf` se aparta hasta 12/255 al principio de la onda (radio < 2σ) por la curvatura, así que las paradas usan el perfil radial exacto: I(r) = ∫ ρ/σ² · e^(−(r−ρ)²/2σ²) · I0e(rρ/σ²) dρ, con la Bessel I0 escalada e integrado por Simpson. Medido contra el pintor de develop (33 paradas): diferencia máxima de 2/255 a progreso 0,05, 0,1, 0,25, 0,5 y 0,75, con el origen por defecto y en una esquina, a escala 1 y 3.
  - impacto: alto
- A3: Las dos capas desenfocadas tienen el mismo color, así que un solo degradado con alfa 1 − (1 − a1)(1 − a2) da lo mismo que pintarlas una sobre otra en `srcOver`.
- A4: Calcular las paradas en cada frame (33 paradas, 2 capas, 9 muestras por integral) cuesta microsegundos en la CPU, frente a dos desenfoques de pantalla completa en la GPU.

## Criterios de aceptación

- AC1: CUANDO se entra con la onda ENTONCES su halo se pinta sin `MaskFilter` (un degradado radial centrado en el origen de la onda), y lo que pinta el aro a progreso 0,25, 0,5 y 0,75 coincide con el pintor de develop dentro de 2/255 por canal, con el origen por defecto y con un toque (prueba que compara imágenes).

## Diseño

- `_RingPainter` pinta las dos capas con desenfoque (desplazamiento, ancho, alfa, σ) = (−10, 20, 0,12, 20) y (4, 8, 0,3, 17) como un solo anillo: `drawCircle` en trazo (o disco si el borde interior llega a 0) entre r0 − w/2 − 3σ y r0 + w/2 + 3σ, con un `RadialGradient` centrado en el origen de la onda. Sus paradas siguen el perfil de A2 multiplicado por alfa × (1 − progreso) y combinado según A3.
- Una capa cuyo radio `radius + offset` no pasa de 0 no se pinta, como en develop (un círculo de radio 0 en trazo no pinta nada).
- La tercera capa (1,5 px, 85 %, sin desenfoque) queda igual.
- La prueba toma el pintor real del árbol (`FrPageTransitionsBuilder(FrTransition.wave)` con una animación fija, cuyo valor se busca por bisección para que la curva dé el progreso pedido) y lo compara con la copia del de develop, pintados sobre `bg0` del tema oscuro.

## Archivos

- modificar lib/core/design/motion/fr_transitions.dart — `_RingPainter` pinta el halo con un degradado radial en vez de `MaskFilter.blur`
- crear test/core/design/motion/fr_wave_ring_test.dart — prueba de AC1: sin `MaskFilter` y píxeles iguales al pintor de develop dentro de 2/255

## Tareas

- [x] T1: Halo de la onda con degradado radial y su prueba de imágenes
  - files: lib/core/design/motion/fr_transitions.dart, test/core/design/motion/fr_wave_ring_test.dart
  - ac: AC1
  - verify: flutter test test/core/design/motion/

## Riesgos

- R1: En Impeller el desenfoque de develop no coincide exactamente con el de Skia, así que en el teléfono la diferencia puede ser algo mayor que en la prueba. Mitigación: el degradado sigue la gaussiana exacta, y C13 lo mira en el SM-S948B.

## Cierre

### Resumen

`_RingPainter` pinta el brillo interior y el halo de la onda como un solo anillo (`drawCircle` en trazo, o disco al principio) con un `RadialGradient` centrado en el origen, en vez de dos trazos del tamaño de la pantalla con `MaskFilter.blur` en cada frame. Sus 33 paradas siguen el perfil radial exacto del desenfoque (convolución en polares con la Bessel I0 escalada, por Simpson) y combinan las dos capas en `srcOver`. El aro nítido de 1,5 px, el recorte y el brillo quedan igual. `fr_wave_ring_test.dart` toma el pintor real del árbol y lo compara con el de develop a progreso 0,25, 0,5 y 0,75, con el origen por defecto y con un toque: diferencia máxima de 2/255. Las 34 pruebas de `test/core/design/motion/` pasan.

### Desviaciones

- Ninguna.

### Decisiones

- La prueba saca el pintor del árbol (`FrPageTransitionsBuilder` con la animación detenida) en vez de hacerlo público con `@visibleForTesting`, que el repositorio no usa.
- Una capa cuyo radio no pasa de 0 no se pinta, como el trazo de radio 0 de develop. Comprobado aparte de progreso 0,006 a 0,97: diferencia máxima de 2/255.

### Pendientes

- P448: medir en el SM-S948B (C13) el costo del brillo de entrada (`colorDodge` a pantalla completa), que queda igual, y mirar el halo en Impeller.
- `fr_transitions.dart` pasa de 300 líneas de código (ya pasaba antes). Separar los pintores de la onda en su propio archivo sería un cambio aparte.
