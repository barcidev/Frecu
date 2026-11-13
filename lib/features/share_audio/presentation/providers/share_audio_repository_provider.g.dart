// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'share_audio_repository_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Repositorio del audio compartido sobre la señalización de la frecu y el
/// canal `frecu/share_audio`. Vive mientras la app: la frecu lo lee al
/// entrar, para no perderse un `share_audio` ni una oferta.

@ProviderFor(shareAudioRepository)
final shareAudioRepositoryProvider = ShareAudioRepositoryProvider._();

/// Repositorio del audio compartido sobre la señalización de la frecu y el
/// canal `frecu/share_audio`. Vive mientras la app: la frecu lo lee al
/// entrar, para no perderse un `share_audio` ni una oferta.

final class ShareAudioRepositoryProvider
    extends
        $FunctionalProvider<
          ShareAudioRepository,
          ShareAudioRepository,
          ShareAudioRepository
        >
    with $Provider<ShareAudioRepository> {
  /// Repositorio del audio compartido sobre la señalización de la frecu y el
  /// canal `frecu/share_audio`. Vive mientras la app: la frecu lo lee al
  /// entrar, para no perderse un `share_audio` ni una oferta.
  ShareAudioRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'shareAudioRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$shareAudioRepositoryHash();

  @$internal
  @override
  $ProviderElement<ShareAudioRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  ShareAudioRepository create(Ref ref) {
    return shareAudioRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ShareAudioRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ShareAudioRepository>(value),
    );
  }
}

String _$shareAudioRepositoryHash() =>
    r'85adb86eb0d96b2e93db6a76983b8ddc6196fcce';
