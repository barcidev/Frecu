import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/core/constants/cloud_config.dart';
import 'package:frecu/core/error/failure.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/account/data/datasources/account_api_datasource.dart';
import 'package:frecu/features/account/data/datasources/account_local_datasource.dart';
import 'package:frecu/features/account/data/datasources/social_sign_in_datasource.dart';
import 'package:frecu/features/account/data/repositories/account_repository_impl.dart';
import 'package:frecu/features/account/domain/entities/account.dart';
import 'package:frecu/features/account/domain/entities/auth_provider.dart';
import 'package:frecu/features/pro/domain/entities/pro_plan.dart';
import 'package:frecu/features/pro/domain/entities/store_purchase.dart';

import '../account_fakes.dart';

class _FakeSocial implements SocialSignInDataSource {
  Result<SocialCredential> next = const Result.success(GoogleCredential('g'));
  int signOuts = 0;

  @override
  List<AuthProvider> get providers => const [
    AuthProvider.google,
    AuthProvider.apple,
  ];

  @override
  Future<Result<SocialCredential>> signIn(AuthProvider provider) async => next;

  @override
  Future<void> signOut() async => signOuts++;
}

class _FakeApi extends AccountApiDataSource {
  _FakeApi() : super(config: const CloudConfig('https://join.frecu.app'));

  Result<SignedIn> signedIn = const Result.success((
    session: 's-1',
    account: googleAccount,
  ));
  Result<Fetched>? fetched;
  Completer<Result<Fetched>>? fetchGate;
  Result<void> deleted = const Result.success(null);
  Result<Account> linked = const Result.success(googleAccount);
  final calls = <String>[];

  @override
  Future<Result<SignedIn>> signInGoogle(String idToken) async {
    calls.add('google:$idToken');
    return signedIn;
  }

  @override
  Future<Result<SignedIn>> signInApple({
    required String identityToken,
    required String authorizationCode,
    String? givenName,
    String? familyName,
  }) async {
    calls.add('apple:$identityToken:$authorizationCode:$givenName');
    return signedIn;
  }

  @override
  Future<Result<Fetched>> fetch(String session) async {
    calls.add('fetch:$session');
    final gate = fetchGate;
    if (gate != null) return gate.future;
    return fetched ??
        const Result.success((account: googleAccount, session: null));
  }

  @override
  Future<Result<void>> delete(String session) async {
    calls.add('delete:$session');
    return deleted;
  }

  @override
  Future<Result<Account>> link(String session, StorePurchase purchase) async {
    calls.add('link:$session');
    return linked;
  }
}

void main() {
  late _FakeSocial social;
  late _FakeApi api;
  late MemorySecureStore store;

  setUp(() {
    social = _FakeSocial();
    api = _FakeApi();
    store = MemorySecureStore();
  });

  AccountRepositoryImpl repo() => AccountRepositoryImpl(
    social: social,
    api: api,
    local: AccountLocalDataSource(store),
  );

  test('entrar con Google guarda la sesión y la cuenta cifradas', () async {
    final repository = repo();
    final result = await repository.signIn(AuthProvider.google);
    expect(result.dataOrNull, googleAccount);
    expect(api.calls, ['google:g']);
    expect(await repository.session(), 's-1');
    expect(store.values['account.session'], 's-1');

    // Al abrir de nuevo, la cuenta guardada aparece sin internet.
    final again = repo();
    expect(
      await again.watchAccount().firstWhere((a) => a != null),
      googleAccount,
    );
  });

  test('entrar con Apple manda el código y el nombre', () async {
    social.next = const Result.success(
      AppleCredential(
        identityToken: 'id',
        authorizationCode: 'code',
        givenName: 'Jorge',
      ),
    );
    await repo().signIn(AuthProvider.apple);
    expect(api.calls, ['apple:id:code:Jorge']);
  });

  test('cancelar la hoja no llama al servidor', () async {
    social.next = const Result.failure(
      Failure.account(AccountFailureReason.cancelled),
    );
    final result = await repo().signIn(AuthProvider.google);
    expect(
      result.failureOrNull,
      const Failure.account(AccountFailureReason.cancelled),
    );
    expect(api.calls, isEmpty);
  });

  test('refrescar con la sesión vencida sale de la cuenta', () async {
    final repository = repo();
    await repository.signIn(AuthProvider.google);
    api.fetched = const Result.failure(
      Failure.account(AccountFailureReason.noSession),
    );
    final result = await repository.refresh();
    expect(result.dataOrNull, isNull);
    expect(await repository.session(), isNull);
    expect(store.values, isEmpty);
  });

  test('refrescar guarda la sesión renovada', () async {
    final repository = repo();
    await repository.signIn(AuthProvider.google);
    api.fetched = const Result.success((
      account: googleAccount,
      session: 's-2',
    ));
    final result = await repository.refresh();
    expect(result.dataOrNull, googleAccount);
    expect(await repository.session(), 's-2');
    expect(store.values['account.session'], 's-2');
  });

  test('cambiar de cuenta y cancelar conserva la sesión actual', () async {
    final repository = repo();
    await repository.signIn(AuthProvider.google);
    social.next = const Result.failure(
      Failure.account(AccountFailureReason.cancelled),
    );
    final result = await repository.signIn(AuthProvider.google);
    expect(result.isFailure, isTrue);
    expect(social.signOuts, 1);
    expect(await repository.session(), 's-1');
  });

  test('un no_session tardío de la sesión vieja no borra la nueva', () async {
    final repository = repo();
    await repository.signIn(AuthProvider.google);
    api.fetchGate = Completer();
    final refreshing = repository.refresh();
    api.signedIn = const Result.success((
      session: 's-2',
      account: googleAccount,
    ));
    await repository.signIn(AuthProvider.google);
    api.fetchGate!.complete(
      const Result.failure(Failure.account(AccountFailureReason.noSession)),
    );
    await refreshing;
    expect(await repository.session(), 's-2');
    expect(store.values['account.session'], 's-2');
  });

  test('refrescar sin red conserva la cuenta', () async {
    final repository = repo();
    await repository.signIn(AuthProvider.google);
    api.fetched = const Result.failure(
      Failure.account(AccountFailureReason.network),
    );
    final result = await repository.refresh();
    expect(result.isFailure, isTrue);
    expect(await repository.session(), 's-1');
  });

  test('borrar la cuenta la olvida y cierra la sesión de Google', () async {
    final repository = repo();
    await repository.signIn(AuthProvider.google);
    final result = await repository.delete();
    expect(result.isSuccess, isTrue);
    expect(api.calls.last, 'delete:s-1');
    expect(await repository.session(), isNull);
    expect(social.signOuts, 1);
  });

  test('si borrar falla por red, la cuenta sigue', () async {
    final repository = repo();
    await repository.signIn(AuthProvider.google);
    api.deleted = const Result.failure(
      Failure.account(AccountFailureReason.network),
    );
    expect((await repository.delete()).isFailure, isTrue);
    expect(await repository.session(), 's-1');
  });

  test('vincular sin sesión falla sin llamar al servidor', () async {
    final result = await repo().linkPurchase(
      const StorePurchase.play(
        productId: 'frecu_pro_annual',
        purchaseToken: 't',
      ),
    );
    expect(
      result.failureOrNull,
      const Failure.account(AccountFailureReason.noSession),
    );
    expect(api.calls, isEmpty);
  });

  test('vincular guarda la cuenta con Pro', () async {
    final repository = repo();
    await repository.signIn(AuthProvider.google);
    final withPro = googleAccount.copyWith(
      pro: AccountPro(
        plan: ProPlan.annual,
        store: ProStore.play,
        expiresAt: DateTime.utc(2027),
      ),
    );
    api.linked = Result.success(withPro);
    await repository.linkPurchase(
      const StorePurchase.play(
        productId: 'frecu_pro_annual',
        purchaseToken: 't',
      ),
    );
    expect(await repository.watchAccount().first, withPro);
  });
}
