---
kind: standard
epic: 20261112-leer-el-qr-de-una-imagen-en-el-escaner
slice: C1
---

# Prototipo y icono: botón «Elegir imagen» con icono de galería en la barra del escáner del prototipo (components.js, screens.js) y FrIcons.gallery en la app, fuera de values

## Objetivo

La barra del escáner del prototipo muestra, entre el título y la linterna, un botón «Elegir imagen» con icono de galería. La app gana `FrIcons.gallery` con el mismo trazo, para usarlo en el corte C3.

## Fuera de alcance

- Conectar el botón en `ScanQrPage` o `ScanTopBar` (corte C3).
- Selector de imágenes y dependencia `image_picker` (corte C2).
- Añadir el icono a `FrIcons.values` o tocar las pruebas del catálogo.

## Supuestos

- A1: El icono de galería (marco con montaña y sol) sigue el estilo de trazo de los iconos existentes, en cuadrícula 24x24.

## Criterios de aceptación

- AC1: CUANDO se abre el escáner ENTONCES la barra superior muestra, entre el título y la linterna, un botón «Elegir imagen» con icono de galería, en el prototipo `docs/diseno/prototipo` y en la app.
  - test: manual

## Diseño

- `components.js`: nuevo trazo `gallery` en `ICONS`, junto a `flash`.
- `screens.js`: la barra del escáner añade `UI.ibtn('gallery', { label: 'Elegir imagen', attrs: 'data-gallery' })` antes de la linterna.
- `fr_icons.dart`: `FrIcons.gallery` en el bloque de iconos fuera de `values`, con los mismos trazos.

## Archivos

- modificar docs/diseno/prototipo/components.js — trazo del icono `gallery`
- modificar docs/diseno/prototipo/screens.js — botón en la barra del escáner
- modificar lib/core/design/icons/fr_icons.dart — `FrIcons.gallery` fuera de `values`

## Tareas

- [x] T1: Botón «Elegir imagen» en la barra del escáner del prototipo
  - files: docs/diseno/prototipo/components.js, docs/diseno/prototipo/screens.js
  - ac: AC1
  - verify: grep -q "gallery" docs/diseno/prototipo/components.js && grep -q "Elegir imagen" docs/diseno/prototipo/screens.js
- [x] T2: FrIcons.gallery en la app, fuera de values
  - files: lib/core/design/icons/fr_icons.dart
  - ac: AC1
  - verify: flutter analyze lib/core/design/icons/fr_icons.dart

## Cierre

### Resumen

La barra del escáner del prototipo muestra el botón «Elegir imagen» con icono de galería entre el título y la linterna, y la app tiene `FrIcons.gallery` fuera de `values`.

### Desviaciones (respecto al plan)

- Ninguna.

### Decisiones

- El trazo es el mismo en `components.js` y `fr_icons.dart` (marco, sol y montañas), para que el prototipo y la app coincidan.

### Pendientes

- Conectar el botón en `ScanQrPage` y el selector de imágenes (cortes C2 y C3).
