import 'package:frecu/features/lobby/data/datasources/image_picker_datasource.dart';
import 'package:frecu/features/lobby/domain/repositories/qr_image_picker.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'qr_image_picker_provider.g.dart';

/// Selector de imágenes de la galería para leer un QR.
@riverpod
QrImagePicker qrImagePicker(Ref ref) => ImagePickerDataSource();
