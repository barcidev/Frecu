import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/pro/domain/entities/pro_entitlement.dart';
import 'package:frecu/features/pro/domain/entities/pro_offer.dart';
import 'package:frecu/features/pro/domain/entities/pro_plan.dart';
import 'package:frecu/features/pro/domain/entities/store_purchase.dart';

/// Suscripción a Frecu Pro por la tienda del teléfono (Google Play o App
/// Store). La tienda decide si este teléfono es Pro; con cuenta de Frecu,
/// cada compra se manda además al servidor ([watchPurchases]) para que valga
/// en todos los teléfonos de la cuenta.
abstract interface class ProRepository {
  /// El derecho a Pro que conoce el teléfono, o nulo; empieza con el
  /// guardado y cambia con cada compra, renovación o restauración.
  Stream<ProEntitlement?> watchEntitlement();

  /// Los planes a la venta con su precio. Falla con `Failure.network` si la
  /// tienda no responde.
  Future<Result<List<ProOffer>>> offers();

  /// Abre la hoja de compra de la tienda para [plan]. El resultado llega por
  /// [watchEntitlement]; falla si no se pudo abrir. Con [accountToken] (el
  /// UUID de la cuenta de Frecu con sesión), la compra queda ligada a esa
  /// cuenta en la tienda (`appAccountToken` / `obfuscatedAccountId`).
  Future<Result<void>> buy(ProPlan plan, {String? accountToken});

  /// Pide a la tienda las compras de esta cuenta. Falla si la tienda no
  /// responde.
  Future<Result<void>> restore();

  /// Pide a la tienda, sin preguntar nada a la persona, las compras que ya
  /// conoce; llegan por [watchPurchases]. Para ligar a la cuenta un Pro
  /// comprado antes (o con una versión sin cuentas).
  Future<void> syncPurchases();

  /// Cada compra, renovación o restauración de Pro que entrega la tienda.
  Stream<StorePurchase> watchPurchases();

  /// La última compra de Pro que vio este teléfono (guardada), o nula.
  Future<StorePurchase?> lastPurchase();
}
