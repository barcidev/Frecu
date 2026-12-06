// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'ads_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Repositorio de anuncios: AdMob en Android e iOS; fuera de ellos (y en las
/// pruebas) no hay anuncios.

@ProviderFor(adsRepository)
final adsRepositoryProvider = AdsRepositoryProvider._();

/// Repositorio de anuncios: AdMob en Android e iOS; fuera de ellos (y en las
/// pruebas) no hay anuncios.

final class AdsRepositoryProvider
    extends $FunctionalProvider<AdsRepository, AdsRepository, AdsRepository>
    with $Provider<AdsRepository> {
  /// Repositorio de anuncios: AdMob en Android e iOS; fuera de ellos (y en las
  /// pruebas) no hay anuncios.
  AdsRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'adsRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$adsRepositoryHash();

  @$internal
  @override
  $ProviderElement<AdsRepository> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  AdsRepository create(Ref ref) {
    return adsRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AdsRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AdsRepository>(value),
    );
  }
}

String _$adsRepositoryHash() => r'84faa331bb1b1eaa10b0c70350aa7e59f9c805f9';

/// Si hay que mostrar anuncios: no con Pro.

@ProviderFor(showsAds)
final showsAdsProvider = ShowsAdsProvider._();

/// Si hay que mostrar anuncios: no con Pro.

final class ShowsAdsProvider extends $FunctionalProvider<bool, bool, bool>
    with $Provider<bool> {
  /// Si hay que mostrar anuncios: no con Pro.
  ShowsAdsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'showsAdsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$showsAdsHash();

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    return showsAds(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$showsAdsHash() => r'76ba9058c9957ef43b04b7be789b4993aa46efc2';

/// Si Ajustes debe ofrecer cambiar el consentimiento de anuncios: solo con
/// anuncios y donde la ley lo exige.

@ProviderFor(adsPrivacyOptionsRequired)
final adsPrivacyOptionsRequiredProvider = AdsPrivacyOptionsRequiredProvider._();

/// Si Ajustes debe ofrecer cambiar el consentimiento de anuncios: solo con
/// anuncios y donde la ley lo exige.

final class AdsPrivacyOptionsRequiredProvider
    extends $FunctionalProvider<AsyncValue<bool>, bool, FutureOr<bool>>
    with $FutureModifier<bool>, $FutureProvider<bool> {
  /// Si Ajustes debe ofrecer cambiar el consentimiento de anuncios: solo con
  /// anuncios y donde la ley lo exige.
  AdsPrivacyOptionsRequiredProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'adsPrivacyOptionsRequiredProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$adsPrivacyOptionsRequiredHash();

  @$internal
  @override
  $FutureProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<bool> create(Ref ref) {
    return adsPrivacyOptionsRequired(ref);
  }
}

String _$adsPrivacyOptionsRequiredHash() =>
    r'bbc0a6abf763529e98dddb43885d8c7df0aadb0b';

/// Antes de abrir una frecu: si la regla lo deja, muestra el video y espera
/// a que se cierre. Nunca falla ni espera más de [interstitialTimeout] a que
/// cargue.

@ProviderFor(beforeOpeningRoom)
final beforeOpeningRoomProvider = BeforeOpeningRoomProvider._();

/// Antes de abrir una frecu: si la regla lo deja, muestra el video y espera
/// a que se cierre. Nunca falla ni espera más de [interstitialTimeout] a que
/// cargue.

final class BeforeOpeningRoomProvider
    extends
        $FunctionalProvider<
          Future<void> Function(),
          Future<void> Function(),
          Future<void> Function()
        >
    with $Provider<Future<void> Function()> {
  /// Antes de abrir una frecu: si la regla lo deja, muestra el video y espera
  /// a que se cierre. Nunca falla ni espera más de [interstitialTimeout] a que
  /// cargue.
  BeforeOpeningRoomProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'beforeOpeningRoomProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$beforeOpeningRoomHash();

  @$internal
  @override
  $ProviderElement<Future<void> Function()> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  Future<void> Function() create(Ref ref) {
    return beforeOpeningRoom(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Future<void> Function() value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Future<void> Function()>(value),
    );
  }
}

String _$beforeOpeningRoomHash() => r'587d474fad5186f5eb0096004457e2ed051b2c19';
