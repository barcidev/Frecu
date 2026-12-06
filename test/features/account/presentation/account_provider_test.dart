import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/core/error/failure.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/account/domain/entities/account.dart';
import 'package:frecu/features/account/domain/entities/auth_provider.dart';
import 'package:frecu/features/account/presentation/providers/account_provider.dart';
import 'package:frecu/features/pro/domain/entities/pro_plan.dart';
import 'package:frecu/features/pro/domain/entities/store_purchase.dart';
import 'package:frecu/features/pro/presentation/providers/pro_provider.dart';

import '../account_fakes.dart';

final _now = DateTime.utc(2026, 12, 5);
const _purchase = StorePurchase.play(
  productId: 'frecu_pro_annual',
  purchaseToken: 'tok',
);

ProviderContainer _container(FakeAccountRepository repo, FakeProStore store) {
  final container = ProviderContainer(
    overrides: [
      accountRepositoryProvider.overrideWithValue(repo),
      proRepositoryProvider.overrideWithValue(store),
      proClockProvider.overrideWithValue(() => _now),
    ],
  );
  addTearDown(container.dispose);
  container.listen(accountProvider, (_, _) {});
  return container;
}

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  test('entrar vincula la última compra de este teléfono', () async {
    final repo = FakeAccountRepository();
    final store = FakeProStore()..last = _purchase;
    final container = _container(repo, store);
    await _settle();
    final failure = await container
        .read(accountProvider.notifier)
        .signIn(AuthProvider.google);
    expect(failure, isNull);
    expect(repo.linked, [_purchase]);
    expect(container.read(accountProvider).signedIn, isTrue);
  });

  test('una compra nueva se vincula solo con sesión', () async {
    final repo = FakeAccountRepository();
    final store = FakeProStore();
    final container = _container(repo, store);
    await _settle();
    store.purchases.add(_purchase);
    await _settle();
    expect(repo.linked, isEmpty);

    await container.read(accountProvider.notifier).signIn(AuthProvider.apple);
    store.purchases.add(_purchase);
    await _settle();
    expect(repo.linked, [_purchase]);
  });

  test('si la compra es de otra cuenta, lo deja avisar', () async {
    final repo = FakeAccountRepository(initial: googleAccount)
      ..nextLink = const Result.failure(
        Failure.account(AccountFailureReason.taken, hint: 'j•••@icloud.com'),
      );
    final store = FakeProStore();
    final container = _container(repo, store);
    await _settle();
    store.purchases.add(_purchase);
    await _settle();
    await _settle();
    expect(container.read(accountProvider).takenBy, 'j•••@icloud.com');
    container.read(accountProvider.notifier).dismissTaken();
    expect(container.read(accountProvider).takenBy, isNull);
  });

  test('al abrir con sesión, refresca la cuenta una vez', () async {
    final repo = FakeAccountRepository(initial: googleAccount);
    _container(repo, FakeProStore());
    await _settle();
    await _settle();
    expect(repo.refreshes, 1);
  });

  test('cancelar la hoja devuelve el motivo sin cambiar la cuenta', () async {
    final repo = FakeAccountRepository()
      ..nextSignIn = const Result.failure(
        Failure.account(AccountFailureReason.cancelled),
      );
    final container = _container(repo, FakeProStore());
    final failure = await container
        .read(accountProvider.notifier)
        .signIn(AuthProvider.google);
    expect(failure, const Failure.account(AccountFailureReason.cancelled));
    expect(container.read(accountProvider).signedIn, isFalse);
    expect(container.read(accountProvider).signingIn, isNull);
  });

  test('es Pro por la cuenta aunque la tienda de este teléfono no', () async {
    final repo = FakeAccountRepository(
      initial: googleAccount.copyWith(
        pro: AccountPro(
          plan: ProPlan.annual,
          store: ProStore.appStore,
          expiresAt: DateTime.utc(2027, 12, 3),
        ),
      ),
    );
    final container = _container(repo, FakeProStore());
    await _settle();
    expect(container.read(isProProvider), isTrue);

    await container.read(accountProvider.notifier).signOut();
    expect(container.read(isProProvider), isFalse);
  });

  test('el Pro vencido de la cuenta no cuenta', () async {
    final repo = FakeAccountRepository(
      initial: googleAccount.copyWith(
        pro: AccountPro(
          plan: ProPlan.monthly,
          store: ProStore.play,
          expiresAt: DateTime.utc(2026, 11, 30),
        ),
      ),
    );
    final container = _container(repo, FakeProStore());
    await _settle();
    expect(container.read(isProProvider), isFalse);
  });

  group('auditoría antes de publicar (bloque C)', () {
    test('C9: al entrar pide a la tienda las compras que ya conoce', () async {
      final repo = FakeAccountRepository();
      final store = FakeProStore();
      final container = _container(repo, store);
      await _settle();
      await container.read(accountProvider.notifier).signIn(AuthProvider.apple);
      await _settle();
      expect(store.syncs, 1);
      // Lo que entrega la tienda se vincula.
      store.purchases.add(_purchase);
      await _settle();
      expect(repo.linked, [_purchase]);
    });

    test(
      'C9: al abrir con sesión y sin compra guardada, sincroniza la tienda',
      () async {
        final repo = FakeAccountRepository(initial: googleAccount);
        final store = FakeProStore();
        _container(repo, store);
        await _settle();
        await _settle();
        expect(store.syncs, 1);
      },
    );

    test(
      'C7: al abrir con compra guardada la vincula una vez y no sincroniza',
      () async {
        final repo = FakeAccountRepository(initial: googleAccount);
        final store = FakeProStore()..last = _purchase;
        _container(repo, store);
        await _settle();
        await _settle();
        expect(repo.refreshes, 1);
        expect(repo.linked, [_purchase]);
        expect(store.syncs, 0);
      },
    );

    test(
      'C2: comprar con sesión pasa el token de la cuenta a la tienda',
      () async {
        const token = '1e3d7923-44a5-53ca-969e-da2f29fffec7';
        final repo = FakeAccountRepository(
          initial: googleAccount.copyWith(storeToken: token),
        );
        final store = FakeProStore();
        final container = _container(repo, store);
        await _settle();
        await container.read(proProvider.notifier).buy(ProPlan.monthly);
        expect(store.buys, [(ProPlan.monthly, token)]);

        repo.account = null;
        await _settle();
        await container.read(proProvider.notifier).buy(ProPlan.annual);
        expect(store.buys.last, (ProPlan.annual, null));
      },
    );
  });
}
