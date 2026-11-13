import 'package:frecu/core/result/result.dart';

/// Contrato del selector de imágenes de la galería para leer un QR.
abstract interface class QrImagePicker {
  /// Si este teléfono puede abrir la galería (Android e iOS).
  bool get isSupported;

  /// Abre la galería y devuelve la ruta de la imagen elegida, o null si la
  /// persona cancela. Si el selector falla, da un `Failure` en vez de lanzar.
  Future<Result<String?>> pick();
}
