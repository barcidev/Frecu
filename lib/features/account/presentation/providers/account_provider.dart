import 'dart:async';
import 'dart:io';

import 'package:frecu/core/constants/cloud_config.dart';
import 'package:frecu/core/error/failure.dart';
import 'package:frecu/core/logging/app_logger.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/account/data/datasources/account_api_datasource.dart';
import 'package:frecu/features/account/data/datasources/account_local_datasource.dart';
import 'package:frecu/features/account/data/datasources/social_sign_in_datasource.dart';
import 'package:frecu/features/account/data/repositories/account_repository_impl.dart';
import 'package:frecu/features/account/domain/entities/account.dart';
import 'package:frecu/features/account/domain/entities/auth_provider.dart';
import 'package:frecu/features/account/domain/repositories/account_repository.dart';
import 'package:frecu/features/pro/domain/entities/store_purchase.dart';
import 'package:frecu/features/pro/presentation/providers/pro_provider.dart';
import 'package:frecu/features/settings/data/datasources/secure_key_value_store.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'account_provider.freezed.dart';
part 'account_provider.g.dart';

/// Repositorio de la cuenta: con punto de encuentro, en Android e iOS; sin
/// él (o en escritorio y pruebas), sin cuentas.
@Riverpod(keepAlive: true)
AccountRepository accountRepository(Ref ref) {
  const cloud = CloudConfig.fromEnvironment;
  if (!cloud.isEnabled || !(Platform.isAndroid || Platform.isIOS)) {
    return const UnavailableAccountRepository();
  }
  final repository = AccountRepositoryImpl(
    social: PluginSocialSignInDataSource(ios: Platform.isIOS),
    api: AccountApiDataSource(),
    local: AccountLocalDataSource(
      FlutterSecureKeyValueStore(),
      preferences: SharedPreferencesAsync(),
    ),
  );
  ref.onDispose(() => unawaited(repository.dispose()));
  return repository;
}

/// La cuenta vista desde la app.
@freezed
abstract class AccountState with _$AccountState {
  /// Crea el estado; por defecto sin cuenta y sin cargar.
  const factory AccountState({
    /// La cuenta con sesión, o nula.
    Account? account,

    /// Ya se leyó la cuenta guardada.
    @Default(false) bool loaded,

    /// El proveedor con el que se está entrando, o nulo.
    AuthProvider? signingIn,

    /// Se está borrando la cuenta.
    @Default(false) bool deleting,

    /// Correo enmascarado de la otra cuenta a la que ya pertenece la compra
    /// de este teléfono; nulo si no hay conflicto.
    String? takenBy,
  }) = _AccountState;

  const AccountState._();

  /// Si hay sesión.
  bool get signedIn => account != null;
}

/// La cuenta de Frecu: entra, sale, la borra y vincula las compras de Pro de
/// este teléfono mientras haya sesión.
@Riverpod(keepAlive: true)
class AccountNotifier extends _$AccountNotifier {
  @override
  AccountState build() {
    final repository = ref.watch(accountRepositoryProvider);
    final accounts = repository.watchAccount().listen(_onAccount);
    final purchases = ref
        .watch(proRepositoryProvider)
        .watchPurchases()
        .listen((purchase) => unawaited(_link(purchase)));
    ref.onDispose(() {
      unawaited(accounts.cancel());
      unawaited(purchases.cancel());
    });
    return const AccountState();
  }

  bool _refreshed = false;

  void _onAccount(Account? account) {
    final wasLoaded = state.loaded;
    _update((s) => s.copyWith(account: account, loaded: true));
    // Al abrir la app con sesión, una vez: la cuenta al día (Pro renovado
    // o comprado en otro teléfono) y la compra de este teléfono vinculada.
    if (!wasLoaded && account != null && !_refreshed) {
      _refreshed = true;
      unawaited(_refreshAndLink());
    }
  }

  void _update(AccountState Function(AccountState) change) {
    if (ref.mounted) state = change(state);
  }

  Future<void> _refreshAndLink() async {
    await ref.read(accountRepositoryProvider).refresh();
    // Sin prueba guardada (p. ej. Pro de iOS comprado con una versión
    // anterior), se pide a la tienda lo que ya tiene, sin preguntar nada.
    if (!await _linkLast()) await _syncStore();
  }

  /// Entra con [provider]. Devuelve la falla (`cancelled` si la persona
  /// cerró la hoja o ya había un intento en curso) o nula si entró.
  Future<Failure?> signIn(AuthProvider provider) async {
    if (state.signingIn != null) {
      return const Failure.account(AccountFailureReason.cancelled);
    }
    _update((s) => s.copyWith(signingIn: provider));
    final result = await ref.read(accountRepositoryProvider).signIn(provider);
    _update((s) => s.copyWith(signingIn: null));
    switch (result) {
      case Success():
        await _linkLast();
        unawaited(_syncStore());
        return null;
      case FailureResult(:final failure):
        return failure;
    }
  }

  /// El servidor rechazó la sesión guardada: vuelve a leer la cuenta, que la
  /// olvida si de verdad ya no vale.
  Future<void> sessionRejected() async {
    await ref.read(accountRepositoryProvider).refresh();
  }

  /// Sale de la cuenta en este teléfono.
  Future<void> signOut() async {
    await ref.read(accountRepositoryProvider).signOut();
    _update((s) => s.copyWith(takenBy: null));
  }

  /// Borra la cuenta. Devuelve la falla o nula si se borró.
  Future<Failure?> delete() async {
    if (state.deleting) return null;
    _update((s) => s.copyWith(deleting: true));
    final result = await ref.read(accountRepositoryProvider).delete();
    _update((s) => s.copyWith(deleting: false, takenBy: null));
    return result.failureOrNull;
  }

  /// Ya se mostró el aviso de la compra de otra cuenta.
  void dismissTaken() => _update((s) => s.copyWith(takenBy: null));

  /// Vincula la última compra guardada; `false` si no hay ninguna.
  Future<bool> _linkLast() async {
    final purchase = await ref.read(proRepositoryProvider).lastPurchase();
    if (purchase == null) return false;
    await _link(purchase);
    return true;
  }

  /// Pide a la tienda las compras que ya conoce; cada una llega por
  /// `watchPurchases` y se vincula a la cuenta.
  Future<void> _syncStore() async {
    if (!ref.mounted || !state.signedIn) return;
    await ref.read(proRepositoryProvider).syncPurchases();
  }

  Future<void> _link(StorePurchase purchase) async {
    if (!state.signedIn) return;
    final result = await ref
        .read(accountRepositoryProvider)
        .linkPurchase(purchase);
    if (result case FailureResult(:final failure)) {
      final taken = failure.maybeWhen(
        account: (reason, hint) =>
            reason == AccountFailureReason.taken ? (hint ?? '') : null,
        orElse: () => null,
      );
      if (taken != null) {
        _update((s) => s.copyWith(takenBy: taken));
      } else {
        AppLogger.w('Could not link the Pro purchase: $failure');
      }
    }
  }
}

/// Con qué se puede entrar en este teléfono, en el orden en que se muestra.
/// Vacío: la app no ofrece cuentas.
@Riverpod(keepAlive: true)
List<AuthProvider> accountProviders(Ref ref) =>
    ref.watch(accountRepositoryProvider).providers;
