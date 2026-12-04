// Derecho a Frecu Pro sin servidor: cuánto vale cada compra o confirmación
// de la tienda y cuál gana entre dos.
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/pro/domain/entities/pro_entitlement.dart';
import 'package:frecu/features/pro/domain/entities/pro_plan.dart';

void main() {
  final paidAt = DateTime(2026, 12, 4, 10);

  group('ProPlan', () {
    test('cada plan tiene su producto y se encuentra por él', () {
      expect(ProPlan.monthly.productId, 'frecu_pro_monthly');
      expect(ProPlan.annual.productId, 'frecu_pro_annual');
      expect(ProPlan.fromProductId('frecu_pro_annual'), ProPlan.annual);
      expect(ProPlan.fromProductId('otra_cosa'), isNull);
    });
  });

  group('ProEntitlement', () {
    test('una compra mensual vale su periodo más el margen', () {
      final entitlement = ProEntitlement.paid(ProPlan.monthly, paidAt);
      expect(
        entitlement.validUntil,
        paidAt.add(const Duration(days: 31)).add(ProEntitlement.grace),
      );
      expect(
        entitlement.activeAt(paidAt.add(const Duration(days: 33))),
        isTrue,
      );
      expect(
        entitlement.activeAt(paidAt.add(const Duration(days: 35))),
        isFalse,
      );
    });

    test('una compra anual vale un año más el margen', () {
      final entitlement = ProEntitlement.paid(ProPlan.annual, paidAt);
      expect(
        entitlement.activeAt(paidAt.add(const Duration(days: 368))),
        isTrue,
      );
      expect(
        entitlement.activeAt(paidAt.add(const Duration(days: 370))),
        isFalse,
      );
    });

    test('lo confirmado por la tienda vale la ventana de confirmación', () {
      final entitlement = ProEntitlement.confirmed(ProPlan.annual, paidAt);
      expect(
        entitlement.validUntil,
        paidAt.add(ProEntitlement.confirmedWindow),
      );
    });

    test('vence justo en su fecha', () {
      final entitlement = ProEntitlement(
        plan: ProPlan.monthly,
        validUntil: paidAt,
      );
      expect(entitlement.activeAt(paidAt), isFalse);
      expect(
        entitlement.activeAt(paidAt.subtract(const Duration(seconds: 1))),
        isTrue,
      );
    });

    test('entre dos gana el que dura más; sin otro, este', () {
      final short = ProEntitlement.paid(ProPlan.monthly, paidAt);
      final long = ProEntitlement.paid(ProPlan.annual, paidAt);
      expect(short.longest(long), long);
      expect(long.longest(short), long);
      expect(short.longest(null), short);
    });
  });
}
