import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/pro/domain/entities/pro_entitlement.dart';
import 'package:frecu/features/pro/domain/entities/pro_offer.dart';
import 'package:frecu/features/pro/domain/entities/pro_plan.dart';

/// Suscripción a Frecu Pro por la tienda del teléfono (Google Play o App
/// Store), sin cuenta ni servidor propio.
abstract interface class ProRepository {
  /// El derecho a Pro que conoce el teléfono, o nulo; empieza con el
  /// guardado y cambia con cada compra, renovación o restauración.
  Stream<ProEntitlement?> watchEntitlement();

  /// Los planes a la venta con su precio. Falla con `Failure.network` si la
  /// tienda no responde.
  Future<Result<List<ProOffer>>> offers();

  /// Abre la hoja de compra de la tienda para [plan]. El resultado llega por
  /// [watchEntitlement]; falla si no se pudo abrir.
  Future<Result<void>> buy(ProPlan plan);

  /// Pide a la tienda las compras de esta cuenta. Falla si la tienda no
  /// responde.
  Future<Result<void>> restore();
}
