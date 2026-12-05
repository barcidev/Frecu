// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'account_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Repositorio de la cuenta: con punto de encuentro, en Android e iOS; sin
/// él (o en escritorio y pruebas), sin cuentas.

@ProviderFor(accountRepository)
final accountRepositoryProvider = AccountRepositoryProvider._();

/// Repositorio de la cuenta: con punto de encuentro, en Android e iOS; sin
/// él (o en escritorio y pruebas), sin cuentas.

final class AccountRepositoryProvider
    extends
        $FunctionalProvider<
          AccountRepository,
          AccountRepository,
          AccountRepository
        >
    with $Provider<AccountRepository> {
  /// Repositorio de la cuenta: con punto de encuentro, en Android e iOS; sin
  /// él (o en escritorio y pruebas), sin cuentas.
  AccountRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'accountRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$accountRepositoryHash();

  @$internal
  @override
  $ProviderElement<AccountRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AccountRepository create(Ref ref) {
    return accountRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AccountRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AccountRepository>(value),
    );
  }
}

String _$accountRepositoryHash() => r'5753072017b71ad55621a169a7648444593f5396';

/// La cuenta de Frecu: entra, sale, la borra y vincula las compras de Pro de
/// este teléfono mientras haya sesión.

@ProviderFor(AccountNotifier)
final accountProvider = AccountNotifierProvider._();

/// La cuenta de Frecu: entra, sale, la borra y vincula las compras de Pro de
/// este teléfono mientras haya sesión.
final class AccountNotifierProvider
    extends $NotifierProvider<AccountNotifier, AccountState> {
  /// La cuenta de Frecu: entra, sale, la borra y vincula las compras de Pro de
  /// este teléfono mientras haya sesión.
  AccountNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'accountProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$accountNotifierHash();

  @$internal
  @override
  AccountNotifier create() => AccountNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AccountState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AccountState>(value),
    );
  }
}

String _$accountNotifierHash() => r'8f649303bf7ff46e086735108cdca5a5cf4050cc';

/// La cuenta de Frecu: entra, sale, la borra y vincula las compras de Pro de
/// este teléfono mientras haya sesión.

abstract class _$AccountNotifier extends $Notifier<AccountState> {
  AccountState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AccountState, AccountState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AccountState, AccountState>,
              AccountState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// Con qué se puede entrar en este teléfono, en el orden en que se muestra.
/// Vacío: la app no ofrece cuentas.

@ProviderFor(accountProviders)
final accountProvidersProvider = AccountProvidersProvider._();

/// Con qué se puede entrar en este teléfono, en el orden en que se muestra.
/// Vacío: la app no ofrece cuentas.

final class AccountProvidersProvider
    extends
        $FunctionalProvider<
          List<AuthProvider>,
          List<AuthProvider>,
          List<AuthProvider>
        >
    with $Provider<List<AuthProvider>> {
  /// Con qué se puede entrar en este teléfono, en el orden en que se muestra.
  /// Vacío: la app no ofrece cuentas.
  AccountProvidersProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'accountProvidersProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$accountProvidersHash();

  @$internal
  @override
  $ProviderElement<List<AuthProvider>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  List<AuthProvider> create(Ref ref) {
    return accountProviders(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<AuthProvider> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<AuthProvider>>(value),
    );
  }
}

String _$accountProvidersHash() => r'5dca21845b77a1048df408be39e2af35da5c09f8';
