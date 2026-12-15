// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_update_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Actualización dentro de la app con Google Play: solo en Android; nula en
/// iOS, web y escritorio (y en las pruebas).

@ProviderFor(appUpdateCoordinator)
final appUpdateCoordinatorProvider = AppUpdateCoordinatorProvider._();

/// Actualización dentro de la app con Google Play: solo en Android; nula en
/// iOS, web y escritorio (y en las pruebas).

final class AppUpdateCoordinatorProvider
    extends
        $FunctionalProvider<
          AppUpdateCoordinator?,
          AppUpdateCoordinator?,
          AppUpdateCoordinator?
        >
    with $Provider<AppUpdateCoordinator?> {
  /// Actualización dentro de la app con Google Play: solo en Android; nula en
  /// iOS, web y escritorio (y en las pruebas).
  AppUpdateCoordinatorProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'appUpdateCoordinatorProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$appUpdateCoordinatorHash();

  @$internal
  @override
  $ProviderElement<AppUpdateCoordinator?> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AppUpdateCoordinator? create(Ref ref) {
    return appUpdateCoordinator(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AppUpdateCoordinator? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AppUpdateCoordinator?>(value),
    );
  }
}

String _$appUpdateCoordinatorHash() =>
    r'4ab28412d84eae224d535d50ff499aaddaf6be40';
