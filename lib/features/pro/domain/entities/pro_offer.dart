import 'package:frecu/features/pro/domain/entities/pro_plan.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'pro_offer.freezed.dart';

/// Plan de Frecu Pro a la venta, con el precio que muestra la tienda.
@freezed
abstract class ProOffer with _$ProOffer {
  /// Crea la oferta del [plan] a [price], ya formateado por la tienda en la
  /// moneda de quien compra.
  const factory ProOffer({required ProPlan plan, required String price}) =
      _ProOffer;
}
