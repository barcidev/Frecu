// Cuándo sale el video antes de abrir una frecu: nunca con Pro y como mucho
// uno cada 20 minutos.
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/ads/domain/usecases/interstitial_policy.dart';

void main() {
  const policy = InterstitialPolicy();
  final now = DateTime(2026, 12, 4, 10);

  test('sin video antes, sale', () {
    expect(policy.allows(pro: false, now: now), isTrue);
  });

  test('con Pro nunca sale', () {
    expect(policy.allows(pro: true, now: now), isFalse);
  });

  test('si el último salió hace menos de 20 minutos, no sale', () {
    expect(
      policy.allows(
        pro: false,
        now: now,
        lastShownAt: now.subtract(const Duration(minutes: 19)),
      ),
      isFalse,
    );
  });

  test('a los 20 minutos del último vuelve a salir', () {
    expect(
      policy.allows(
        pro: false,
        now: now,
        lastShownAt: now.subtract(const Duration(minutes: 20)),
      ),
      isTrue,
    );
  });

  test('un último en el futuro (reloj cambiado) no bloquea', () {
    expect(
      policy.allows(
        pro: false,
        now: now,
        lastShownAt: now.add(const Duration(hours: 2)),
      ),
      isTrue,
    );
  });
}
