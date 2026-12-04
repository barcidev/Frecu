/// Plan de Frecu Pro: lo paga quien abre la frecu y vale para toda ella.
enum ProPlan {
  /// Se renueva cada mes.
  monthly(productId: 'frecu_pro_monthly', period: Duration(days: 31)),

  /// Se renueva cada año.
  annual(productId: 'frecu_pro_annual', period: Duration(days: 366));

  const ProPlan({required this.productId, required this.period});

  /// Id del producto de suscripción, igual en Google Play y en el App Store.
  final String productId;

  /// Lo que dura un periodo pagado, redondeado hacia arriba.
  final Duration period;

  /// El plan con [productId], o nulo si no es de Frecu Pro.
  static ProPlan? fromProductId(String productId) {
    for (final plan in values) {
      if (plan.productId == productId) return plan;
    }
    return null;
  }
}
