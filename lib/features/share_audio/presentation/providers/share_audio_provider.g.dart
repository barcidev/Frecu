// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'share_audio_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// El audio compartido existe en este sistema (Android o iOS): solo entonces
/// se crea el repositorio y su canal `frecu/share_audio`. Compartir, además,
/// exige Android 10 o más ([SharedAudioState.supported]).

@ProviderFor(shareAudioAvailable)
final shareAudioAvailableProvider = ShareAudioAvailableProvider._();

/// El audio compartido existe en este sistema (Android o iOS): solo entonces
/// se crea el repositorio y su canal `frecu/share_audio`. Compartir, además,
/// exige Android 10 o más ([SharedAudioState.supported]).

final class ShareAudioAvailableProvider
    extends $FunctionalProvider<bool, bool, bool>
    with $Provider<bool> {
  /// El audio compartido existe en este sistema (Android o iOS): solo entonces
  /// se crea el repositorio y su canal `frecu/share_audio`. Compartir, además,
  /// exige Android 10 o más ([SharedAudioState.supported]).
  ShareAudioAvailableProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'shareAudioAvailableProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$shareAudioAvailableHash();

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    return shareAudioAvailable(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$shareAudioAvailableHash() =>
    r'90b17b2eb908425fffb6c6d0c2f212d1e71a5484';

/// Avisos de fin del audio compartido gratis de la frecu.

@ProviderFor(sharedAudioLimit)
final sharedAudioLimitProvider = SharedAudioLimitProvider._();

/// Avisos de fin del audio compartido gratis de la frecu.

final class SharedAudioLimitProvider
    extends
        $FunctionalProvider<
          AsyncValue<SharedAudioLimitHit>,
          SharedAudioLimitHit,
          Stream<SharedAudioLimitHit>
        >
    with
        $FutureModifier<SharedAudioLimitHit>,
        $StreamProvider<SharedAudioLimitHit> {
  /// Avisos de fin del audio compartido gratis de la frecu.
  SharedAudioLimitProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'sharedAudioLimitProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$sharedAudioLimitHash();

  @$internal
  @override
  $StreamProviderElement<SharedAudioLimitHit> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<SharedAudioLimitHit> create(Ref ref) {
    return sharedAudioLimit(ref);
  }
}

String _$sharedAudioLimitHash() => r'23329e78e08789c15e6927caa7c095a989a74dd3';

/// Audio compartido de la frecu activa: quién comparte, el nivel y las
/// personas que lo oyen, y el volumen propio del audio ajeno.
///
/// Vive mientras la app; la pantalla de la frecu lo lee al entrar para que el
/// repositorio no se pierda el `share_audio` ni la oferta de quien ya
/// comparte. Fuera de Android e iOS no crea el repositorio.

@ProviderFor(SharedAudio)
final sharedAudioProvider = SharedAudioProvider._();

/// Audio compartido de la frecu activa: quién comparte, el nivel y las
/// personas que lo oyen, y el volumen propio del audio ajeno.
///
/// Vive mientras la app; la pantalla de la frecu lo lee al entrar para que el
/// repositorio no se pierda el `share_audio` ni la oferta de quien ya
/// comparte. Fuera de Android e iOS no crea el repositorio.
final class SharedAudioProvider
    extends $NotifierProvider<SharedAudio, SharedAudioState> {
  /// Audio compartido de la frecu activa: quién comparte, el nivel y las
  /// personas que lo oyen, y el volumen propio del audio ajeno.
  ///
  /// Vive mientras la app; la pantalla de la frecu lo lee al entrar para que el
  /// repositorio no se pierda el `share_audio` ni la oferta de quien ya
  /// comparte. Fuera de Android e iOS no crea el repositorio.
  SharedAudioProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'sharedAudioProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$sharedAudioHash();

  @$internal
  @override
  SharedAudio create() => SharedAudio();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SharedAudioState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SharedAudioState>(value),
    );
  }
}

String _$sharedAudioHash() => r'615a8586676de93487b86ca8be28456b0b415c73';

/// Audio compartido de la frecu activa: quién comparte, el nivel y las
/// personas que lo oyen, y el volumen propio del audio ajeno.
///
/// Vive mientras la app; la pantalla de la frecu lo lee al entrar para que el
/// repositorio no se pierda el `share_audio` ni la oferta de quien ya
/// comparte. Fuera de Android e iOS no crea el repositorio.

abstract class _$SharedAudio extends $Notifier<SharedAudioState> {
  SharedAudioState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<SharedAudioState, SharedAudioState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<SharedAudioState, SharedAudioState>,
              SharedAudioState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
