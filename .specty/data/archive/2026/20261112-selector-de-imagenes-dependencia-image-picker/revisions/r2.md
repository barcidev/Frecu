---
kind: standard
epic: 20261112-leer-el-qr-de-una-imagen-en-el-escaner
slice: C2
allowedDependencies:
  - image_picker
---

# Selector de imágenes: dependencia image_picker, contrato QrImagePicker, datasource y provider, con su prueba

## Objetivo

Dar a la app un selector de imágenes de la galería (sin cámara ni permisos nuevos) que devuelve la ruta de la imagen elegida, o nada si la persona cancela. Es la base para leer un QR desde una imagen en el escáner.

## Fuera de alcance

- Leer el QR de la imagen y cambiar la pantalla del escáner (otros cortes).
- Cámara, permisos nuevos en AndroidManifest o Info.plist.

## Supuestos

- A1: image_picker usa PHPicker en iOS y Photo Picker en Android, sin permisos de almacenamiento.
- A2: la prueba reemplaza la llamada al plugin con una función inyectada.

## Criterios de aceptación

- AC1: CUANDO la persona elige una imagen ENTONCES `QrImagePicker.pick()` devuelve éxito con su ruta.
- AC2: CUANDO la persona cancela la selección ENTONCES devuelve éxito con null y nada cambia.
- AC3: CUANDO el selector del plugin falla ENTONCES devuelve un `Failure` en vez de lanzar.

## Diseño

Interfaz de dominio `QrImagePicker` (`Future<Result<String?>> pick()`), implementada por `ImagePickerDataSource` con `ImagePicker().pickImage(source: gallery)`; el selector del plugin se inyecta para pruebas. Provider `@riverpod` que lo expone.

## Archivos

- modificar pubspec.yaml — dependencia image_picker
- modificar pubspec.lock — resolución de image_picker
- crear lib/features/lobby/domain/repositories/qr_image_picker.dart — contrato
- crear lib/features/lobby/data/datasources/image_picker_datasource.dart — implementación con image_picker
- crear lib/features/lobby/presentation/providers/qr_image_picker_provider.dart — provider
- crear lib/features/lobby/presentation/providers/qr_image_picker_provider.g.dart — generado
- crear test/features/lobby/data/image_picker_datasource_test.dart — pruebas elige, cancela y falla

## Tareas

- [x] T1: Dependencia, contrato, datasource y provider
  - files: pubspec.yaml, pubspec.lock, lib/features/lobby/domain/repositories/qr_image_picker.dart, lib/features/lobby/data/datasources/image_picker_datasource.dart, lib/features/lobby/presentation/providers/qr_image_picker_provider.dart, lib/features/lobby/presentation/providers/qr_image_picker_provider.g.dart
  - ac: AC1, AC2, AC3
  - verify: flutter analyze
- [x] T2: Pruebas del selector
  - files: test/features/lobby/data/image_picker_datasource_test.dart
  - ac: AC1, AC2, AC3
  - verify: flutter test test/features/lobby/data/image_picker_datasource_test.dart

## Cierre

### Resumen

Dependencia image_picker, contrato `QrImagePicker` (`pick()` y `isSupported`), `ImagePickerDataSource` solo galería con selector inyectable, provider `qrImagePicker` y tres pruebas (elige, cancela, falla).

### Desviaciones

- Se añadió `isSupported` al contrato para cumplir `one_member_abstracts` sin `// ignore:`.
- Se amplió el alcance a `.flutter-plugins-dependencies` (generado por `pub add`).
- Las pruebas se escribieron en T2, no antes del código de T1.

### Decisiones

- Fallos del plugin se devuelven como `Failure.unexpected`.

### Pendientes

- Usar el selector en el escáner y leer el QR de la imagen (cortes siguientes).
