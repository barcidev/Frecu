import 'package:freezed_annotation/freezed_annotation.dart';

part 'store_purchase.freezed.dart';

/// Prueba de una compra de Frecu Pro hecha en la tienda del teléfono, con lo
/// que el servidor necesita para validarla con Apple o Google y guardarla en
/// la cuenta de Frecu.
@freezed
sealed class StorePurchase with _$StorePurchase {
  /// Compra del App Store: el id de su transacción (`purchaseID`).
  const factory StorePurchase.appStore({
    required String productId,
    required String transactionId,
  }) = AppStorePurchase;

  /// Compra de Google Play: su token de compra.
  const factory StorePurchase.play({
    required String productId,
    required String purchaseToken,
  }) = PlayPurchase;
}
