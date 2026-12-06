// CUANDO la compra de esta tienda ya pertenece a otra cuenta de Frecu
// ENTONCES la app lo avisa con la hoja en cualquier pantalla, no solo en Pro.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/app/app.dart';
import 'package:frecu/app/router/app_router.dart';
import 'package:frecu/core/error/failure.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/account/presentation/providers/account_provider.dart';
import 'package:frecu/features/account/presentation/widgets/pro_account_strip.dart';
import 'package:frecu/features/pro/domain/entities/store_purchase.dart';
import 'package:frecu/features/pro/presentation/providers/pro_provider.dart';
import 'package:frecu/i18n/strings.g.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../features/account/account_fakes.dart';

void main() {
  testWidgets('la hoja de compra de otra cuenta aparece fuera de la pantalla '
      'Pro', (tester) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    final repo = FakeAccountRepository(initial: googleAccount)
      ..nextLink = const Result.failure(
        Failure.account(AccountFailureReason.taken, hint: 'j•••@icloud.com'),
      );
    final store = FakeProStore();
    final container = ProviderContainer(
      overrides: [
        accountRepositoryProvider.overrideWithValue(repo),
        proRepositoryProvider.overrideWithValue(store),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      TranslationProvider(
        child: UncontrolledProviderScope(
          container: container,
          child: FrecuApp(appRouter: AppRouter(), showIntro: false),
        ),
      ),
    );
    await tester.pump();

    store.purchases.add(
      const StorePurchase.play(
        productId: 'frecu_pro_annual',
        purchaseToken: 'tok',
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.byType(AccountTakenSheet), findsOneWidget);
    expect(container.read(accountProvider).takenBy, isNull);
  });
}
