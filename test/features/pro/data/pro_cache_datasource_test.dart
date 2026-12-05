// La prueba de la última compra de Pro se guarda para vincularla a la cuenta
// al entrar (también en iOS, donde StoreKit no la vuelve a entregar sola).
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/pro/data/datasources/pro_cache_datasource.dart';
import 'package:frecu/features/pro/domain/entities/store_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  ProCacheDataSource cache() => ProCacheDataSource(SharedPreferencesAsync());

  test('sin compra guardada responde nula', () async {
    expect(await cache().readPurchase(), isNull);
  });

  test('guarda y lee una compra del App Store', () async {
    const purchase = StorePurchase.appStore(
      productId: 'frecu_pro_annual',
      transactionId: '2000000123',
    );
    await cache().writePurchase(purchase);
    expect(await cache().readPurchase(), purchase);
  });

  test('una compra de Play reemplaza a la anterior', () async {
    await cache().writePurchase(
      const StorePurchase.appStore(
        productId: 'frecu_pro_annual',
        transactionId: '1',
      ),
    );
    const play = StorePurchase.play(
      productId: 'frecu_pro_monthly',
      purchaseToken: 'tok',
    );
    await cache().writePurchase(play);
    expect(await cache().readPurchase(), play);
  });
}
