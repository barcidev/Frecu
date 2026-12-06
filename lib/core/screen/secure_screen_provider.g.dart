// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'secure_screen_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Protección de la pantalla mientras se muestra la invitación.

@ProviderFor(secureScreen)
final secureScreenProvider = SecureScreenProvider._();

/// Protección de la pantalla mientras se muestra la invitación.

final class SecureScreenProvider
    extends $FunctionalProvider<SecureScreen, SecureScreen, SecureScreen>
    with $Provider<SecureScreen> {
  /// Protección de la pantalla mientras se muestra la invitación.
  SecureScreenProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'secureScreenProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$secureScreenHash();

  @$internal
  @override
  $ProviderElement<SecureScreen> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  SecureScreen create(Ref ref) {
    return secureScreen(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SecureScreen value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SecureScreen>(value),
    );
  }
}

String _$secureScreenHash() => r'214651245866b272051c22337a88740e0af6b836';
