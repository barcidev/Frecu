---
kind: standard
epic: 20261112-leer-el-qr-de-una-imagen-en-el-escaner
slice: C3
---

# ScanQrPage: botón en ScanTopBar, lectura de la imagen con imageAnalyzer, avisos «sin QR», «QR ajeno» e «imagen ilegible» (también sin cámara), textos en es y en, y pruebas con dobles; prueba manual en teléfonos reales

## Objetivo

El escáner muestra un botón «Elegir imagen» entre el título y la linterna: abre la galería (contrato `QrImagePicker` de C2), analiza la imagen con `imageAnalyzer` y trata el QR como si lo hubiera leído la cámara. Funciona también sin cámara y avisa cuando no hay QR, es ajeno o la imagen no se puede leer.

## Fuera de alcance

- Cambiar la lectura con cámara, el análisis del enlace `frecu://join` o la tarjeta «Frecu encontrada».
- Leer varios QR de una imagen o pegar desde el portapapeles.

## Supuestos

- A1: `MobileScannerController.analyzeImage` funciona sin cámara encendida en teléfonos reales (se comprueba a mano, AC10).
  - impacto: alto
- A2: Las pruebas inyectan el selector con `qrImagePickerProvider` y el análisis con `imageAnalyzer`.

## Criterios de aceptación

- AC2: CUANDO se elige una imagen con una invitación válida ENTONCES la retícula se cierra y aparece la tarjeta «Frecu encontrada» con Unirme.
- AC3: CUANDO se elige una imagen sin QR ENTONCES se ve «No hay ningún QR en esa imagen.» en lugar de la indicación y el escáner sigue buscando.
- AC4: CUANDO se elige una imagen con un QR que no es de Frecu ENTONCES se ve «Este QR no es una invitación de Frecu.».
- AC6: CUANDO la cámara está denegada o no disponible ENTONCES el botón de imagen sigue activo, sus avisos se ven en el aviso de la cámara y una invitación válida abre la tarjeta.
- AC7: CUANDO falla abrir o analizar la imagen ENTONCES se ve «No se pudo leer la imagen.» sin cerrar la pantalla.
- AC8: CUANDO la app está en inglés ENTONCES los textos nuevos salen en inglés, sin texto directo en widgets.
- AC9: CUANDO ya hay una invitación leída o se está uniendo ENTONCES el botón de imagen no responde.
- AC10: CUANDO se lee un QR desde la galería en un teléfono real (Android e iPhone) ENTONCES se une igual que con la cámara.
  - test: manual

## Diseño

- `ScanQrPage` recibe `imageAnalyzer` (`Future<BarcodeCapture?> Function(String path)`, por defecto `_camera?.analyzeImage`) y reutiliza `_onBarcode`.
- `ScanTopBar` recibe `onPickImage` (nulo si hay invitación o se une) con `FrIcons.gallery`.
- Un aviso de imagen (`sin QR` o `ilegible`) sustituye a la indicación en `ScanHint` y se muestra en `ScanCameraUnavailable`; se borra al leer otro QR o al elegir otra imagen.
- Textos `lobby.join.scan.pickImage`, `noQrInImage`, `imageUnreadable` en es y en.

## Archivos

- modificar lib/features/lobby/presentation/pages/scan_qr_page.dart — botón, lectura de imagen y avisos
- modificar lib/i18n/strings.i18n.json — textos en español
- modificar lib/i18n/strings_en.i18n.json — textos en inglés
- crear test/features/lobby/presentation/scan_qr_image_test.dart — pruebas con dobles

## Tareas

- [x] T1: Textos, botón, lectura de imagen y avisos en ScanQrPage
  - files: lib/features/lobby/presentation/pages/scan_qr_page.dart, lib/i18n/strings.i18n.json, lib/i18n/strings_en.i18n.json
  - ac: AC2, AC3, AC4, AC6, AC7, AC8, AC9
  - verify: flutter analyze
- [x] T2: Pruebas con dobles
  - files: test/features/lobby/presentation/scan_qr_image_test.dart
  - ac: AC2, AC3, AC4, AC6, AC7, AC8, AC9, AC10
  - verify: flutter test test/features/lobby/presentation/scan_qr_image_test.dart test/features/lobby/presentation/scan_qr_page_test.dart

## Cierre

### Resumen

El escáner tiene el botón «Elegir imagen» (icono de galería) entre el título y la linterna: abre la galería con `QrImagePicker`, analiza la imagen con `imageAnalyzer` (por defecto `MobileScannerController.analyzeImage`) y reutiliza `_onBarcode`. Avisos «sin QR», «QR ajeno» e «imagen ilegible» también sin cámara; textos en es y en; ocho pruebas con dobles.

### Desviaciones

- Ninguna; se partió `build` y `_pickImage` en métodos (`_overlay`, `_readImage`, `_actions`) por los límites de Specty.

### Decisiones

- El aviso de imagen sustituye a la indicación y se borra al leer otro QR, elegir otra imagen o pulsar «Escanear otro QR».
- Sin analizador disponible se avisa «imagen ilegible».

### Pendientes

- AC10: probar a mano en Android e iPhone reales (P321); `analyzeImage` no funciona en el simulador iOS.
