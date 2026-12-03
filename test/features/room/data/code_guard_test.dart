// AC4: CUANDO `CodeGuard.admits` se consulta después de que vencieron (más de `lockout`) los intentos fallidos de unas direcciones ENTONCES esas direcciones salen del registro (`trackedAddresses`) y solo quedan las que tienen intentos vigentes; el bloqueo sigue igual: 5 códigos incorrectos desde una dirección la bloquean (rechaza incluso el código correcto, sin afectar a otras) y, pasado `lockout`, la admite.
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/room/data/datasources/signaling_connection.dart';

void main() {
  late DateTime now;

  setUp(() => now = DateTime(2026, 12, 2, 10));

  CodeGuard guard() => CodeGuard(
    maxAttempts: 5,
    lockout: const Duration(minutes: 1),
    now: () => now,
  );

  bool wrong(CodeGuard codes, String address) =>
      codes.admits(address, '0000', expected: '4821');

  bool right(CodeGuard codes, String address) =>
      codes.admits(address, '4821', expected: '4821');

  test('AC4: olvida las direcciones cuyos intentos vencieron', () {
    final codes = guard();
    for (var i = 0; i < 100; i++) {
      expect(wrong(codes, '10.0.0.$i'), isFalse);
    }
    expect(codes.trackedAddresses, 100);

    now = now.add(const Duration(minutes: 1, seconds: 1));

    expect(right(codes, '10.0.1.1'), isTrue);
    expect(codes.trackedAddresses, 0);
  });

  test('AC4: solo quedan las direcciones con intentos vigentes', () {
    final codes = guard();
    expect(wrong(codes, '10.0.0.1'), isFalse);
    now = now.add(const Duration(seconds: 40));
    expect(wrong(codes, '10.0.0.2'), isFalse);
    now = now.add(const Duration(seconds: 30));

    expect(right(codes, '10.0.0.3'), isTrue);
    expect(codes.trackedAddresses, 1);
  });

  test('AC4: 5 códigos incorrectos bloquean la dirección hasta que pasa el '
      'lockout, sin afectar a otras', () {
    final codes = guard();
    for (var i = 0; i < 5; i++) {
      expect(wrong(codes, '10.0.0.1'), isFalse);
    }

    expect(right(codes, '10.0.0.1'), isFalse);
    expect(right(codes, '10.0.0.2'), isTrue);

    now = now.add(const Duration(seconds: 30));
    expect(right(codes, '10.0.0.1'), isFalse);

    now = now.add(const Duration(seconds: 31));
    expect(right(codes, '10.0.0.1'), isTrue);
    expect(codes.trackedAddresses, 0);
  });

  test('AC2: constantTimeStringEquals compara en tiempo constante valores '
      'iguales, distintos y de distinta longitud', () {
    expect(constantTimeStringEquals('4821', '4821'), isTrue);
    expect(constantTimeStringEquals('', ''), isTrue);
    expect(constantTimeStringEquals('4821', '4822'), isFalse);
    expect(constantTimeStringEquals('4821', '48210'), isFalse);
    expect(constantTimeStringEquals('48210', '4821'), isFalse);
    expect(constantTimeStringEquals('áé', 'áé'), isTrue);
    expect(constantTimeStringEquals('áé', 'ae'), isFalse);
  });
}
