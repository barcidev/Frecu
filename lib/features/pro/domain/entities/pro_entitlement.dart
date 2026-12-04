import 'package:frecu/features/pro/domain/entities/pro_plan.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'pro_entitlement.freezed.dart';

/// Derecho a Frecu Pro que conoce este teléfono, según la última compra o
/// renovación que vio la tienda.
///
/// Sin servidor propio, vale hasta [validUntil]: así la app sigue siendo Pro
/// sin internet (en la red local) y deja de serlo sola si la suscripción no
/// se renueva.
@freezed
abstract class ProEntitlement with _$ProEntitlement {
  /// Crea el derecho del [plan] que vale hasta [validUntil].
  const factory ProEntitlement({
    required ProPlan plan,
    required DateTime validUntil,
  }) = _ProEntitlement;

  const ProEntitlement._();

  /// Derecho de una compra o renovación del [plan] hecha en [paidAt]: el
  /// periodo pagado más [grace].
  factory ProEntitlement.paid(ProPlan plan, DateTime paidAt) => ProEntitlement(
    plan: plan,
    validUntil: paidAt.add(plan.period).add(grace),
  );

  /// Derecho del [plan] que la tienda confirma activo en [now].
  factory ProEntitlement.confirmed(ProPlan plan, DateTime now) =>
      ProEntitlement(plan: plan, validUntil: now.add(confirmedWindow));

  /// Margen tras el fin del periodo pagado, por si la renovación llega tarde
  /// (cobro reintentado o teléfono sin internet unos días).
  static const Duration grace = Duration(days: 3);

  /// Lo que dura el derecho cuando la tienda solo confirma que la
  /// suscripción sigue activa (Google Play, al restaurar): se vuelve a
  /// confirmar en cada apertura con internet.
  static const Duration confirmedWindow = Duration(days: 7);

  /// Si vale en [now].
  bool activeAt(DateTime now) => now.isBefore(validUntil);

  /// El que dura más entre este y [other] (nulo: este).
  ProEntitlement longest(ProEntitlement? other) =>
      other != null && other.validUntil.isAfter(validUntil) ? other : this;
}
