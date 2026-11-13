---
kind: epic
---

# Leer el QR de una imagen en el escáner

## Objetivo

El escáner de QR permite elegir una imagen de la galería y leer la invitación que lleva, igual que con la cámara. Así quien recibe el QR como imagen (captura, WhatsApp) puede unirse sin otro teléfono, también cuando la cámara no está disponible o se negó el permiso.

## Fuera de alcance

- Leer QR de imágenes compartidas hacia Frecu desde otras apps (hoja de compartir del sistema).
- Pegar el QR desde el portapapeles o leer varios QR de una imagen.
- Cambiar la lectura con cámara, el análisis del enlace `frecu://join` o la tarjeta «Frecu encontrada».

## Supuestos

- A1: El selector `image_picker` usa PHPicker en iOS y el Photo Picker de Android, que no piden permiso de galería, así que no se añaden permisos a AndroidManifest ni Info.plist.
  - impacto: alto
- A2: `MobileScannerController.analyzeImage` funciona sin que la cámara esté encendida (también con el permiso denegado) en Android y en iPhone físico.
  - impacto: alto
- A3: La entrada de la galería es un icono en la barra superior, junto a la linterna, y sigue activo sin cámara; la linterna sigue apagada sin cámara.
- A4: El selector y el análisis se inyectan en `ScanQrPage` y en un provider para probarlos con dobles.

## Criterios de aceptación

- AC1: CUANDO se abre el escáner ENTONCES la barra superior muestra, entre el título y la linterna, un botón «Elegir imagen» con icono de galería, en el prototipo `docs/diseno/prototipo` y en la app.
- AC2: CUANDO se elige una imagen con una invitación válida de Frecu ENTONCES ocurre lo mismo que al escanearla con la cámara: la retícula se cierra y aparece la tarjeta «Frecu encontrada» con Unirme.
- AC3: CUANDO se elige una imagen sin QR ENTONCES se ve «No hay ningún QR en esa imagen.» en el lugar de la indicación y el escáner sigue buscando.
- AC4: CUANDO se elige una imagen con un QR que no es de Frecu ENTONCES se ve «Este QR no es una invitación de Frecu.», el mismo mensaje de la cámara.
- AC5: CUANDO se cancela la selección ENTONCES no cambia nada en la pantalla.
- AC6: CUANDO la cámara está denegada o no disponible ENTONCES el botón de imagen sigue activo y sus avisos (sin QR, QR ajeno, imagen ilegible) se ven en el aviso de la cámara; una invitación válida abre la tarjeta.
- AC7: CUANDO falla abrir o analizar la imagen ENTONCES se ve «No se pudo leer la imagen.» sin cerrar la pantalla.
- AC8: CUANDO la app está en inglés ENTONCES los textos nuevos salen en inglés, sin texto directo en widgets.
- AC9: CUANDO ya hay una invitación leída o se está uniendo ENTONCES el botón de imagen no responde.
- AC10: CUANDO se lee un QR desde la galería en un teléfono real (Android e iPhone) ENTONCES se une igual que con la cámara.
  - test: manual

## Diseño

- `domain/repositories/qr_image_picker.dart`: interfaz `QrImagePicker.pick()` que devuelve `Result<String?>` (ruta de la imagen, o `null` si se cancela).
- `data/datasources/image_picker_datasource.dart`: implementación con `image_picker` (galería, sin cámara); provider en `presentation/providers/qr_image_picker_provider.dart`.
- `ScanQrPage` recibe `imageAnalyzer` (opcional, para pruebas; por defecto `MobileScannerController.analyzeImage`) y reutiliza `_onBarcode` para validar la invitación.
- La dependencia `image_picker` se nombra en `allowedDependencies` del corte C2.
- Icono `FrIcons.gallery` del prototipo, fuera de `values` como los del audio compartido, para no tocar las pruebas del catálogo.

## Cortes

- C1: Prototipo y icono: botón «Elegir imagen» con icono de galería en la barra del escáner del prototipo (`components.js`, `screens.js`) y `FrIcons.gallery` en la app, fuera de `values`
  - ac: AC1
- C2: Selector de imágenes: dependencia `image_picker`, contrato `QrImagePicker`, datasource y provider, con su prueba
  - ac: AC5
  - depends: C1
- C3: ScanQrPage: botón en `ScanTopBar`, lectura de la imagen con `imageAnalyzer`, avisos «sin QR», «QR ajeno» e «imagen ilegible» (también sin cámara), textos en es y en, y pruebas con dobles; prueba manual en teléfonos reales
  - ac: AC2, AC3, AC4, AC6, AC7, AC8, AC9, AC10
  - depends: C2

## Riesgos

- R1: `analyzeImage` no funciona en el simulador iOS — solo se prueba en teléfono real; anotado como pendiente.

## Cierre

### Resumen

El escáner de QR tiene un botón «Elegir imagen» (icono de galería) entre el título y la linterna. Elige una imagen de la galería con `image_picker` (PHPicker en iOS, Photo Picker en Android, sin permisos nuevos) y la analiza con `MobileScannerController.analyzeImage`, reutilizando la validación de la lectura con cámara. Avisa «sin QR», «QR ajeno» e «imagen ilegible», también cuando la cámara está denegada o no disponible. Se hizo en tres cortes: C1 prototipo e icono, C2 selector de imágenes y C3 la pantalla del escáner.

### Desviaciones

- El contrato `QrImagePicker` tiene además `isSupported`, para cumplir `one_member_abstracts` sin `// ignore:`.
- El corte C2 amplió su alcance a `.flutter-plugins-dependencies`, versionado, que `pub add` modifica.
- La spec original se rechazó por tamaño (3 módulos) y se pasó a épica.

### Decisiones

- `FrIcons.gallery` va fuera de `FrIcons.values`, como los iconos del audio compartido, para no tocar las pruebas del catálogo.
- El selector y el análisis de imagen se inyectan (`QrImagePicker`, `imageAnalyzer`) para probarlos con dobles.

### Pendientes

- AC10: probar a mano en un Android y un iPhone reales que un QR leído desde la galería une igual que con la cámara. `analyzeImage` no funciona en el simulador iOS (P321).
