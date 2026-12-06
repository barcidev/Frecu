// Frecu Pro en la app: el estado sigue a la tienda (planes, compra,
// restauración y derecho vigente) y la tarjeta de Ajustes invita a ver los
// planes sin Pro o dice el plan y hasta cuándo vale con Pro.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/app/theme/app_theme.dart';
import 'package:frecu/core/error/failure.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/pro/domain/entities/pro_entitlement.dart';
import 'package:frecu/features/pro/domain/entities/pro_offer.dart';
import 'package:frecu/features/pro/domain/entities/pro_plan.dart';
import 'package:frecu/features/pro/domain/entities/store_purchase.dart';
import 'package:frecu/features/pro/domain/repositories/pro_repository.dart';
import 'package:frecu/features/pro/presentation/providers/pro_provider.dart';
import 'package:frecu/features/pro/presentation/widgets/pro_card.dart';
import 'package:frecu/i18n/strings.g.dart';

/// Tienda falsa: el derecho se empuja a mano y la compra se anota.
class _FakeStore implements ProRepository {
  final entitlement = StreamController<ProEntitlement?>.broadcast();
  final bought = <ProPlan>[];
  final tokens = <String?>[];
  bool online = true;
  int restores = 0;

  @override
  Stream<ProEntitlement?> watchEntitlement() => entitlement.stream;

  @override
  Future<Result<List<ProOffer>>> offers() async => online
      ? const Result.success([
          ProOffer(plan: ProPlan.monthly, price: r'$3.900'),
          ProOffer(plan: ProPlan.annual, price: r'$34.900'),
        ])
      : const Result.failure(Failure.network());

  @override
  Future<Result<void>> buy(ProPlan plan, {String? accountToken}) async {
    if (!online) return const Result.failure(Failure.network());
    bought.add(plan);
    tokens.add(accountToken);
    return const Result.success(null);
  }

  @override
  Future<Result<void>> restore() async {
    restores++;
    return online
        ? const Result.success(null)
        : const Result.failure(Failure.network());
  }

  @override
  Future<void> syncPurchases() async {}

  @override
  Stream<StorePurchase> watchPurchases() => const Stream.empty();

  @override
  Future<StorePurchase?> lastPurchase() async => null;
}

final _now = DateTime(2026, 12, 4, 10);

ProviderContainer _container(_FakeStore store) {
  final container = ProviderContainer(
    overrides: [
      proRepositoryProvider.overrideWithValue(store),
      proClockProvider.overrideWithValue(() => _now),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

Future<void> _pumpCard(WidgetTester tester, _FakeStore store) async {
  await tester.pumpWidget(
    TranslationProvider(
      child: ProviderScope(
        overrides: [
          proRepositoryProvider.overrideWithValue(store),
          proClockProvider.overrideWithValue(() => _now),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const Scaffold(body: ProCard()),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.es));

  group('ProNotifier', () {
    test('carga los planes con su precio', () async {
      final container = _container(_FakeStore());
      await container.read(proProvider.notifier).loadOffers();
      final state = container.read(proProvider);
      expect(state.offerOf(ProPlan.annual)?.price, r'$34.900');
      expect(state.offersFailed, isFalse);
    });

    test('sin tienda marca el fallo de los planes', () async {
      final container = _container(_FakeStore()..online = false);
      await container.read(proProvider.notifier).loadOffers();
      expect(container.read(proProvider).offersFailed, isTrue);
      expect(container.read(proProvider).offers, isEmpty);
    });

    test(
      'comprar abre la compra del plan y libera el estado ocupado',
      () async {
        final store = _FakeStore();
        final container = _container(store);
        final outcome = await container
            .read(proProvider.notifier)
            .buy(ProPlan.annual);
        expect(outcome, ProOutcome.done);
        expect(store.bought, [ProPlan.annual]);
        expect(container.read(proProvider).busy, isFalse);
      },
    );

    test('restaurar sin tienda devuelve el fallo', () async {
      final store = _FakeStore()..online = false;
      final container = _container(store);
      expect(
        await container.read(proProvider.notifier).restore(),
        ProOutcome.failed,
      );
      expect(store.restores, 1);
    });

    test('es Pro solo con un derecho vigente ahora', () async {
      final store = _FakeStore();
      final container = _container(store);
      expect(container.read(isProProvider), isFalse);

      store.entitlement.add(ProEntitlement.paid(ProPlan.monthly, _now));
      await Future<void>.delayed(Duration.zero);
      expect(container.read(isProProvider), isTrue);

      store.entitlement.add(
        ProEntitlement(plan: ProPlan.monthly, validUntil: _now),
      );
      await Future<void>.delayed(Duration.zero);
      expect(container.read(isProProvider), isFalse);
    });
  });

  group('ProCard', () {
    testWidgets('sin Pro invita a ver los planes y restaurar', (tester) async {
      await _pumpCard(tester, _FakeStore());

      expect(find.byKey(const Key('pro_card')), findsOneWidget);
      expect(find.text('Frecu Pro'), findsOneWidget);
      expect(find.text('Ver planes'), findsOneWidget);
      expect(find.text('Restaurar compras'), findsOneWidget);
      expect(find.byKey(const Key('pro_manage')), findsNothing);
    });

    testWidgets('con Pro dice el plan y deja gestionarlo', (tester) async {
      final store = _FakeStore();
      await _pumpCard(tester, store);
      store.entitlement.add(ProEntitlement.paid(ProPlan.annual, _now));
      await tester.pump();
      await tester.pump();

      expect(find.text('Frecu Pro · Anual'), findsOneWidget);
      expect(find.textContaining('Vigente hasta el'), findsOneWidget);
      expect(find.byKey(const Key('pro_manage')), findsOneWidget);
      expect(find.text('Ver planes'), findsNothing);
    });
  });
}
