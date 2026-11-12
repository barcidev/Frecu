import 'dart:io';

import 'package:frecu/core/error/failure.dart';
import 'package:frecu/core/logging/app_logger.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/lobby/domain/repositories/qr_image_picker.dart';
import 'package:image_picker/image_picker.dart';

/// Elige una imagen de la galería con `image_picker`: PHPicker en iOS y
/// Photo Picker en Android, solo galería (sin cámara) y sin permisos nuevos.
class ImagePickerDataSource implements QrImagePicker {
  /// Crea la fuente; [pickFromGallery] reemplaza al plugin en pruebas.
  ImagePickerDataSource({Future<XFile?> Function()? pickFromGallery})
    : _pickFromGallery =
          pickFromGallery ??
          (() => ImagePicker().pickImage(source: ImageSource.gallery));

  final Future<XFile?> Function() _pickFromGallery;

  @override
  bool get isSupported => Platform.isAndroid || Platform.isIOS;

  @override
  Future<Result<String?>> pick() async {
    try {
      final file = await _pickFromGallery();
      return Result.success(file?.path);
    } on Object catch (error) {
      AppLogger.d('Image picker: $error');
      return Result.failure(
        Failure.unexpected(
          message: 'No se pudo abrir la galería',
          error: error,
        ),
      );
    }
  }
}
