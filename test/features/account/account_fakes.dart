import 'dart:async';

import 'package:frecu/core/error/failure.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/account/domain/entities/account.dart';
import 'package:frecu/features/account/domain/entities/auth_provider.dart';
import 'package:frecu/features/account/domain/repositories/account_repository.dart';
import 'package:frecu/features/pro/domain/entities/pro_entitlement.dart';
import 'package:frecu/features/pro/domain/entities/pro_offer.dart';
import 'package:frecu/features/pro/domain/entities/pro_plan.dart';
import 'package:frecu/features/pro/domain/entities/store_purchase.dart';
import 'package:frecu/features/pro/domain/repositories/pro_repository.dart';
import 'package:frecu/features/settings/data/datasources/secure_key_value_store.dart';

/// Cuenta de ejemplo de Google.
const googleAccount = Account(
  id: 'acc_1',
  provider: AuthProvider.google,
  email: 'jorge.p@gmail.com',
  name: 'Jorge Palacio',
);

/// Repositorio de cuenta en memoria: entrar responde [nextSignIn] y vincular
/// responde [nextLink]; anota lo que se pidió.
class FakeAccountRepository implements AccountRepository {
  FakeAccountRepository({
    this.providers = const [AuthProvider.google, AuthProvider.apple],
    Account? initial,
  }) : _account = initial;

  @override
  final List<AuthProvider> providers;

  final StreamController<Account?> _controller =
      StreamController<Account?>.broadcast();
  Account? _account;

  Result<Account> nextSignIn = const Result.success(googleAccount);
  Result<Account>? nextLink;
  Result<void> nextDelete = const Result.success(null);
  final signIns = <AuthProvider>[];
  final linked = <StorePurchase>[];
  int refreshes = 0;
  int signOuts = 0;
  int deletes = 0;

  /// Cuenta actual.
  Account? get account => _account;

  set account(Account? value) {
    _account = value;
    _controller.add(value);
  }

  @override
  Stream<Account?> watchAccount() async* {
    yield _account;
    yield* _controller.stream;
  }

  @override
  Future<Result<Account>> signIn(AuthProvider provider) async {
    signIns.add(provider);
    if (nextSignIn case Success(:final data)) account = data;
    return nextSignIn;
  }

  @override
  Future<Result<Account?>> refresh() async {
    refreshes++;
    return Result.success(_account);
  }

  @override
  Future<void> signOut() async {
    signOuts++;
    account = null;
  }

  @override
  Future<Result<void>> delete() async {
    deletes++;
    if (nextDelete.isSuccess) account = null;
    return nextDelete;
  }

  @override
  Future<Result<Account>> linkPurchase(StorePurchase purchase) async {
    linked.add(purchase);
    final result = nextLink ?? Result.success(_account ?? googleAccount);
    if (result case Success(:final data)) account = data;
    return result;
  }

  @override
  Future<String?> session() async => _account == null ? null : 'session-1';
}

/// Tienda falsa para la cuenta: las compras se empujan a mano.
class FakeProStore implements ProRepository {
  final purchases = StreamController<StorePurchase>.broadcast();
  StorePurchase? last;
  int syncs = 0;
  final buys = <(ProPlan, String?)>[];

  @override
  Stream<ProEntitlement?> watchEntitlement() => Stream.value(null);

  @override
  Future<Result<List<ProOffer>>> offers() async =>
      const Result.failure(Failure.network());

  @override
  Future<Result<void>> buy(ProPlan plan, {String? accountToken}) async {
    buys.add((plan, accountToken));
    return const Result.success(null);
  }

  @override
  Future<void> syncPurchases() async => syncs++;

  @override
  Future<Result<void>> restore() async => const Result.success(null);

  @override
  Stream<StorePurchase> watchPurchases() => purchases.stream;

  @override
  Future<StorePurchase?> lastPurchase() async => last;
}

/// Almacén cifrado en memoria.
class MemorySecureStore implements SecureKeyValueStore {
  final values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}
