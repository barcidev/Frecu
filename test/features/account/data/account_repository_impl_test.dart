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
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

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
  Completer<Result<Account>>? linkGate;
  final calls = <String>[];

  @override
  Future<Result<SignedIn>> signInGoogle(String idToken, {String? nonce}) async {
    calls.add(nonce == null ? 'google:$idToken' : 'google:$idToken:$nonce');
    return signedIn;
  }

  @override
  Future<Result<SignedIn>> signInApple({
    required String identityToken,
    required String authorizationCode,
    String? givenName,
    String? familyName,
    String? nonce,
  }) async {
    calls.add(
      'apple:$identityToken:$authorizationCode:$givenName'
      '${nonce == null ? '' : ':$nonce'}',
    );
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
    final gate = linkGate;
    if (gate != null) return gate.future;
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

  group('auditoría antes de publicar (bloque C)', () {
    const play = StorePurchase.play(
      productId: 'frecu_pro_annual',
      purchaseToken: 't',
    );

    test('C4: manda al servidor el nonce en claro de Google y Apple', () async {
      social.next = const Result.success(GoogleCredential('g', nonce: 'n1'));
      final repository = repo();
      await repository.signIn(AuthProvider.google);
      social.next = const Result.success(
        AppleCredential(
          identityToken: 'id',
          authorizationCode: 'c',
          nonce: 'n2',
        ),
      );
      await repository.signIn(AuthProvider.apple);
      expect(api.calls, ['google:g:n1', 'apple:id:c:null:n2']);
    });

    test('C4: el hash del nonce es su SHA-256 en hex', () {
      expect(
        SignInNonce.hash('abc'),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      );
      final nonce = SignInNonce.generate();
      expect(nonce, matches(RegExp(r'^[A-Za-z0-9_-]{43}$')));
      expect(SignInNonce.generate(), isNot(nonce));
    });

    test(
      'C6: en una instalación nueva olvida la sesión que dejó el Keychain',
      () async {
        SharedPreferencesAsyncPlatform.instance =
            InMemorySharedPreferencesAsync.empty();
        final preferences = SharedPreferencesAsync();
        store.values['account.session'] = 's-vieja';
        store.values['account.data'] = '{"id":"acc_1","provider":"google"}';
        AccountRepositoryImpl fresh() => AccountRepositoryImpl(
          social: social,
          api: api,
          local: AccountLocalDataSource(store, preferences: preferences),
        );
        final first = fresh();
        expect(await first.session(), isNull);
        expect(store.values, isEmpty);
        expect(
          await preferences.getBool(AccountLocalDataSource.installedKey),
          isTrue,
        );

        // Ya instalada: la sesión nueva sigue al volver a abrir.
        await first.signIn(AuthProvider.google);
        expect(await fresh().session(), 's-1');
      },
    );

    test('C7: una compra ya vinculada no se vuelve a mandar', () async {
      final repository = repo();
      await repository.signIn(AuthProvider.google);
      await repository.linkPurchase(play);
      await repository.linkPurchase(play);
      expect(api.calls.where((c) => c.startsWith('link:')), hasLength(1));
      expect(store.values['account.linkedPurchase'], 'acc_1|play:t');

      // Tampoco en el siguiente arranque.
      final again = repo();
      await again.watchAccount().firstWhere((a) => a != null);
      await again.linkPurchase(play);
      expect(api.calls.where((c) => c.startsWith('link:')), hasLength(1));
    });

    test(
      'C7: dos avisos seguidos de la misma compra hacen una sola llamada',
      () async {
        final repository = repo();
        await repository.signIn(AuthProvider.google);
        api.linkGate = Completer();
        final first = repository.linkPurchase(play);
        final second = repository.linkPurchase(play);
        await Future<void>.delayed(Duration.zero);
        api.linkGate!.complete(const Result.success(googleAccount));
        expect((await first).isSuccess, isTrue);
        expect((await second).isSuccess, isTrue);
        expect(api.calls.where((c) => c.startsWith('link:')), hasLength(1));
      },
    );

    test(
      'C7: si vincular falla, el siguiente intento vuelve a llamar',
      () async {
        final repository = repo();
        await repository.signIn(AuthProvider.google);
        api.linked = const Result.failure(
          Failure.account(AccountFailureReason.network),
        );
        await repository.linkPurchase(play);
        api.linked = const Result.success(googleAccount);
        await repository.linkPurchase(play);
        expect(api.calls.where((c) => c.startsWith('link:')), hasLength(2));
        expect(store.values['account.linkedPurchase'], 'acc_1|play:t');
      },
    );

    test(
      'C10: guarda el nombre de Apple si la primera llamada falla',
      () async {
        social.next = const Result.success(
          AppleCredential(
            identityToken: 'id',
            authorizationCode: 'c1',
            givenName: 'Jorge',
            familyName: 'Palacio',
            userIdentifier: 'apple-1',
          ),
        );
        api.signedIn = const Result.failure(
          Failure.account(AccountFailureReason.network),
        );
        final repository = repo();
        await repository.signIn(AuthProvider.apple);

        // Apple ya no manda el nombre: se usa el guardado y luego se olvida.
        social.next = const Result.success(
          AppleCredential(
            identityToken: 'id',
            authorizationCode: 'c2',
            userIdentifier: 'apple-1',
          ),
        );
        api.signedIn = const Result.success((
          session: 's-1',
          account: googleAccount,
        ));
        await repository.signIn(AuthProvider.apple);
        expect(api.calls, ['apple:id:c1:Jorge', 'apple:id:c2:Jorge']);
        expect(store.values.containsKey('account.pendingAppleName'), isFalse);
      },
    );

    test(
      'C10: el nombre guardado de otra persona de Apple no se usa',
      () async {
        store.values['account.pendingAppleName'] =
            '{"user":"apple-1","given":"Jorge","family":null}';
        social.next = const Result.success(
          AppleCredential(
            identityToken: 'id',
            authorizationCode: 'c',
            userIdentifier: 'apple-2',
          ),
        );
        await repo().signIn(AuthProvider.apple);
        expect(api.calls, ['apple:id:c:null']);
      },
    );
  });
}
