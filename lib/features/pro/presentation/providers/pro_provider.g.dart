// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'pro_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Reloj de Pro; las pruebas lo reemplazan.

@ProviderFor(proClock)
final proClockProvider = ProClockProvider._();

/// Reloj de Pro; las pruebas lo reemplazan.

final class ProClockProvider
    extends
        $FunctionalProvider<
          DateTime Function(),
          DateTime Function(),
          DateTime Function()
        >
    with $Provider<DateTime Function()> {
  /// Reloj de Pro; las pruebas lo reemplazan.
  ProClockProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'proClockProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$proClockHash();

  @$internal
  @override
  $ProviderElement<DateTime Function()> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  DateTime Function() create(Ref ref) {
    return proClock(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DateTime Function() value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DateTime Function()>(value),
    );
  }
}

String _$proClockHash() => r'f091c65445f248a351b87001b895d4537f262fe9';

/// Repositorio de Frecu Pro: la tienda en Android e iOS; fuera de ellos (y
/// en las pruebas) no hay tienda.

@ProviderFor(proRepository)
final proRepositoryProvider = ProRepositoryProvider._();

/// Repositorio de Frecu Pro: la tienda en Android e iOS; fuera de ellos (y
/// en las pruebas) no hay tienda.

final class ProRepositoryProvider
    extends $FunctionalProvider<ProRepository, ProRepository, ProRepository>
    with $Provider<ProRepository> {
  /// Repositorio de Frecu Pro: la tienda en Android e iOS; fuera de ellos (y
  /// en las pruebas) no hay tienda.
  ProRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'proRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$proRepositoryHash();

  @$internal
  @override
  $ProviderElement<ProRepository> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  ProRepository create(Ref ref) {
    return proRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ProRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ProRepository>(value),
    );
  }
}

String _$proRepositoryHash() => r'8bec4df152ce369ac6f7995ed8a8336035e2ee6c';

/// Frecu Pro: sigue el derecho de la tienda y compra o restaura.

@ProviderFor(ProNotifier)
final proProvider = ProNotifierProvider._();

/// Frecu Pro: sigue el derecho de la tienda y compra o restaura.
final class ProNotifierProvider
    extends $NotifierProvider<ProNotifier, ProState> {
  /// Frecu Pro: sigue el derecho de la tienda y compra o restaura.
  ProNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'proProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$proNotifierHash();

  @$internal
  @override
  ProNotifier create() => ProNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ProState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ProState>(value),
    );
  }
}

String _$proNotifierHash() => r'e1f9fe9dd2498aef26144f15c4a03714249f1834';

/// Frecu Pro: sigue el derecho de la tienda y compra o restaura.

abstract class _$ProNotifier extends $Notifier<ProState> {
  ProState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ProState, ProState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ProState, ProState>,
              ProState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// Si este teléfono tiene Frecu Pro vigente ahora: por su tienda o por la
/// cuenta de Frecu con sesión (Pro comprado en otro teléfono).

@ProviderFor(isPro)
final isProProvider = IsProProvider._();

/// Si este teléfono tiene Frecu Pro vigente ahora: por su tienda o por la
/// cuenta de Frecu con sesión (Pro comprado en otro teléfono).

final class IsProProvider extends $FunctionalProvider<bool, bool, bool>
    with $Provider<bool> {
  /// Si este teléfono tiene Frecu Pro vigente ahora: por su tienda o por la
  /// cuenta de Frecu con sesión (Pro comprado en otro teléfono).
  IsProProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'isProProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$isProHash();

  @$internal
  @override
  $ProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  bool create(Ref ref) {
    return isPro(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$isProHash() => r'e48fa481f88775214d88554838b0ef4af3742fff';
