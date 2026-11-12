// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'qr_image_picker_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Selector de imágenes de la galería para leer un QR.

@ProviderFor(qrImagePicker)
final qrImagePickerProvider = QrImagePickerProvider._();

/// Selector de imágenes de la galería para leer un QR.

final class QrImagePickerProvider
    extends $FunctionalProvider<QrImagePicker, QrImagePicker, QrImagePicker>
    with $Provider<QrImagePicker> {
  /// Selector de imágenes de la galería para leer un QR.
  QrImagePickerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'qrImagePickerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$qrImagePickerHash();

  @$internal
  @override
  $ProviderElement<QrImagePicker> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  QrImagePicker create(Ref ref) {
    return qrImagePicker(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(QrImagePicker value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<QrImagePicker>(value),
    );
  }
}

String _$qrImagePickerHash() => r'9e04e475e21ad1ca82777c6ab2f6a92e174aa489';
