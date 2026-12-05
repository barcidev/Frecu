import 'package:frecu/features/pro/domain/entities/pro_entitlement.dart';
import 'package:frecu/features/pro/domain/entities/pro_plan.dart';
import 'package:frecu/features/pro/domain/entities/store_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Guarda en el teléfono el último derecho a Pro, para seguir siendo Pro sin
/// internet (en la red local) hasta que venza.
class ProCacheDataSource {
  /// Crea la caché sobre las preferencias del teléfono.
  ProCacheDataSource(this._preferences);

  final SharedPreferencesAsync _preferences;

  static const String _planKey = 'pro.plan';
  static const String _validUntilKey = 'pro.validUntil';
  static const String _purchaseStoreKey = 'pro.purchase.store';
  static const String _purchaseProductKey = 'pro.purchase.product';
  static const String _purchaseIdKey = 'pro.purchase.id';

  /// El derecho guardado, o nulo si no hay o no se pudo leer.
  Future<ProEntitlement?> read() async {
    final productId = await _preferences.getString(_planKey);
    final validUntil = await _preferences.getInt(_validUntilKey);
    if (productId == null || validUntil == null) return null;
    final plan = ProPlan.fromProductId(productId);
    if (plan == null) return null;
    return ProEntitlement(
      plan: plan,
      validUntil: DateTime.fromMillisecondsSinceEpoch(validUntil),
    );
  }

  /// Guarda [entitlement]; nulo lo borra.
  Future<void> write(ProEntitlement? entitlement) async {
    if (entitlement == null) {
      await _preferences.remove(_planKey);
      await _preferences.remove(_validUntilKey);
      return;
    }
    await _preferences.setString(_planKey, entitlement.plan.productId);
    await _preferences.setInt(
      _validUntilKey,
      entitlement.validUntil.millisecondsSinceEpoch,
    );
  }

  /// La última compra guardada, o nula.
  Future<StorePurchase?> readPurchase() async {
    final store = await _preferences.getString(_purchaseStoreKey);
    final productId = await _preferences.getString(_purchaseProductKey);
    final id = await _preferences.getString(_purchaseIdKey);
    if (productId == null || id == null) return null;
    return switch (store) {
      'app_store' => StorePurchase.appStore(
        productId: productId,
        transactionId: id,
      ),
      'play' => StorePurchase.play(productId: productId, purchaseToken: id),
      _ => null,
    };
  }

  /// Guarda [purchase] como la última vista.
  Future<void> writePurchase(StorePurchase purchase) async {
    final (store, productId, id) = switch (purchase) {
      AppStorePurchase(:final productId, :final transactionId) => (
        'app_store',
        productId,
        transactionId,
      ),
      PlayPurchase(:final productId, :final purchaseToken) => (
        'play',
        productId,
        purchaseToken,
      ),
    };
    await _preferences.setString(_purchaseStoreKey, store);
    await _preferences.setString(_purchaseProductKey, productId);
    await _preferences.setString(_purchaseIdKey, id);
  }
}
