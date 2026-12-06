import 'dart:async';

import 'package:frecu/core/error/failure.dart';
import 'package:frecu/core/logging/app_logger.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/account/data/datasources/account_api_datasource.dart';
import 'package:frecu/features/account/data/datasources/account_local_datasource.dart';
import 'package:frecu/features/account/data/datasources/social_sign_in_datasource.dart';
import 'package:frecu/features/account/domain/entities/account.dart';
import 'package:frecu/features/account/domain/entities/auth_provider.dart';
import 'package:frecu/features/account/domain/repositories/account_repository.dart';
import 'package:frecu/features/pro/domain/entities/store_purchase.dart';

/// Cuenta de Frecu: las hojas de Google y Apple, la API del punto de
/// encuentro y la copia cifrada en el teléfono.
class AccountRepositoryImpl implements AccountRepository {
  /// Crea el repositorio y carga la cuenta guardada.
  AccountRepositoryImpl({
    required this._social,
    required this._api,
    required this._local,
  }) {
    unawaited(_start());
  }

  final SocialSignInDataSource _social;
  final AccountApiDataSource _api;
  final AccountLocalDataSource _local;

  final StreamController<Account?> _controller =
      StreamController<Account?>.broadcast();
  Account? _account;
  String? _session;
  bool _loaded = false;
  final Completer<void> _ready = Completer<void>();

  /// Vinculaciones en curso por clave ([_linkKey]): una compra que llega dos
  /// veces seguidas (al abrir y al restaurar) se manda una sola vez.
  final Map<String, Future<Result<Account>>> _linking = {};

  Future<void> _start() async {
    try {
      if (await _local.forgetIfReinstalled()) {
        AppLogger.i('Fresh install: forgot the account left in the keychain');
      }
    } on Object catch (e, st) {
      AppLogger.w('Could not check for a fresh install', e, st);
    }
    try {
      _session = await _local.readSession();
      _account = _session == null ? null : await _local.readAccount();
    } on Object catch (e, st) {
      AppLogger.w('Could not read the saved account', e, st);
    }
    _loaded = true;
    _ready.complete();
    _emit();
  }

  @override
  List<AuthProvider> get providers =>
      _api.isAvailable ? _social.providers : const [];

  @override
  Stream<Account?> watchAccount() async* {
    if (_loaded) yield _account;
    yield* _controller.stream;
  }

  @override
  Future<String?> session() async {
    await _ready.future;
    return _session;
  }

  @override
  Future<Result<Account>> signIn(AuthProvider provider) async {
    if (!providers.contains(provider)) {
      return const Result.failure(
        Failure.account(AccountFailureReason.notConfigured),
      );
    }
    // Con sesión (cambiar de cuenta), Google debe volver a ofrecer el
    // selector en vez de entrar solo con la misma cuenta. La sesión actual
    // sigue hasta que la nueva llegue.
    if (await session() != null) await _social.signOut();
    final credential = await _social.signIn(provider);
    final signedIn = switch (credential) {
      FailureResult(:final failure) => Result<SignedIn>.failure(failure),
      Success(data: GoogleCredential(:final idToken, :final nonce)) =>
        await _api.signInGoogle(idToken, nonce: nonce),
      Success(data: final AppleCredential apple) => await _signInApple(apple),
    };
    switch (signedIn) {
      case FailureResult(:final failure):
        return Result.failure(failure);
      case Success(:final data):
        await _ready.future;
        _session = data.session;
        await _save(data.account, session: data.session);
        return Result.success(data.account);
    }
  }

  /// Entra con Apple. Apple entrega el nombre solo la primera vez: se guarda
  /// en el teléfono hasta que el servidor responda, para no perderlo si esa
  /// primera llamada falla, y se reenvía en el siguiente intento.
  Future<Result<SignedIn>> _signInApple(AppleCredential apple) async {
    var givenName = apple.givenName;
    var familyName = apple.familyName;
    try {
      if (givenName != null || familyName != null) {
        await _local.writePendingAppleName((
          userIdentifier: apple.userIdentifier,
          givenName: givenName,
          familyName: familyName,
        ));
      } else {
        final pending = await _local.readPendingAppleName();
        if (pending != null && pending.userIdentifier == apple.userIdentifier) {
          givenName = pending.givenName;
          familyName = pending.familyName;
        }
      }
    } on Object catch (e, st) {
      AppLogger.w('Could not keep the Apple name', e, st);
    }
    final result = await _api.signInApple(
      identityToken: apple.identityToken,
      authorizationCode: apple.authorizationCode,
      givenName: givenName,
      familyName: familyName,
      nonce: apple.nonce,
    );
    if (result is Success) {
      try {
        await _local.clearPendingAppleName();
      } on Object catch (e, st) {
        AppLogger.w('Could not clear the Apple name', e, st);
      }
    }
    return result;
  }

  @override
  Future<Result<Account?>> refresh() async {
    final session = await this.session();
    if (session == null) return const Result.success(null);
    final result = await _api.fetch(session);
    switch (result) {
      case Success(:final data):
        if (_session != session) return Result.success(_account);
        final renewed = data.session;
        if (renewed != null) _session = renewed;
        await _save(data.account, session: renewed);
        return Result.success(data.account);
      case FailureResult(:final failure):
        if (_isNoSession(failure)) {
          // Una respuesta tardía de una sesión vieja no borra la nueva.
          if (_session != session) return Result.success(_account);
          await _forget();
          return const Result.success(null);
        }
        return Result.failure(failure);
    }
  }

  @override
  Future<void> signOut() async {
    await _ready.future;
    await _forget();
    await _social.signOut();
  }

  @override
  Future<Result<void>> delete() async {
    final session = await this.session();
    if (session == null) return const Result.success(null);
    final result = await _api.delete(session);
    if (result case FailureResult(:final failure) when !_isNoSession(failure)) {
      return Result.failure(failure);
    }
    await _forget();
    await _social.signOut();
    return const Result.success(null);
  }

  @override
  Future<Result<Account>> linkPurchase(StorePurchase purchase) async {
    final session = await this.session();
    final account = _account;
    if (session == null || account == null) {
      return const Result.failure(
        Failure.account(AccountFailureReason.noSession),
      );
    }
    // Ya vinculada a esta cuenta (en este u otro arranque): no se vuelve a
    // mandar. El servidor sigue la compra por su cuenta (renovaciones,
    // reembolsos) al leer la cuenta.
    final key = _linkKey(account.id, purchase);
    if (await _readLinked() == key) return Result.success(account);
    final inFlight = _linking[key];
    if (inFlight != null) return inFlight;
    final future = _link(session, purchase, key);
    _linking[key] = future;
    try {
      return await future;
    } finally {
      unawaited(_linking.remove(key));
    }
  }

  Future<Result<Account>> _link(
    String session,
    StorePurchase purchase,
    String key,
  ) async {
    final result = await _api.link(session, purchase);
    switch (result) {
      case Success(:final data):
        if (_session == session) {
          await _save(data);
          try {
            await _local.writeLinkedPurchase(key);
          } on Object catch (e, st) {
            AppLogger.w('Could not remember the linked purchase', e, st);
          }
        }
        return Result.success(data);
      case FailureResult(:final failure):
        if (_isNoSession(failure) && _session == session) await _forget();
        return Result.failure(failure);
    }
  }

  Future<String?> _readLinked() async {
    try {
      return await _local.readLinkedPurchase();
    } on Object catch (e, st) {
      AppLogger.w('Could not read the linked purchase', e, st);
      return null;
    }
  }

  /// `<cuenta>|<tienda>:<id de la compra>`.
  static String _linkKey(String accountId, StorePurchase purchase) =>
      '$accountId|${switch (purchase) {
        AppStorePurchase(:final transactionId) => 'app_store:$transactionId',
        PlayPurchase(:final purchaseToken) => 'play:$purchaseToken',
      }}';

  static bool _isNoSession(Failure failure) => failure.maybeWhen(
    account: (reason, _) => reason == AccountFailureReason.noSession,
    orElse: () => false,
  );

  Future<void> _save(Account account, {String? session}) async {
    _account = account;
    _emit();
    try {
      if (session != null) {
        await _local.write(session: session, account: account);
      } else {
        await _local.writeAccount(account);
      }
    } on Object catch (e, st) {
      AppLogger.w('Could not save the account', e, st);
    }
  }

  Future<void> _forget() async {
    _session = null;
    _account = null;
    _emit();
    try {
      await _local.clear();
    } on Object catch (e, st) {
      AppLogger.w('Could not clear the saved account', e, st);
    }
  }

  void _emit() {
    if (!_controller.isClosed) _controller.add(_account);
  }

  /// Deja de emitir.
  Future<void> dispose() => _controller.close();
}

/// Sin cuentas (compilación sin punto de encuentro, escritorio o pruebas).
class UnavailableAccountRepository implements AccountRepository {
  /// Crea el repositorio vacío.
  const UnavailableAccountRepository();

  static const Failure _notConfigured = Failure.account(
    AccountFailureReason.notConfigured,
  );

  @override
  List<AuthProvider> get providers => const [];

  @override
  Stream<Account?> watchAccount() => Stream.value(null);

  @override
  Future<Result<Account>> signIn(AuthProvider provider) async =>
      const Result.failure(_notConfigured);

  @override
  Future<Result<Account?>> refresh() async => const Result.success(null);

  @override
  Future<void> signOut() async {}

  @override
  Future<Result<void>> delete() async => const Result.success(null);

  @override
  Future<Result<Account>> linkPurchase(StorePurchase purchase) async =>
      const Result.failure(_notConfigured);

  @override
  Future<String?> session() async => null;
}
