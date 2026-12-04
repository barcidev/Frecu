// Tiempo gratis del audio compartido: lo que queda y cuándo avisar.
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/share_audio/domain/entities/audio_share.dart';
import 'package:frecu/features/share_audio/domain/usecases/shared_audio_allowance.dart';

void main() {
  final now = DateTime(2026, 12, 4, 10);

  AudioShare share({DateTime? endsAt}) => AudioShare(
    sharerId: 'peer_1',
    mine: true,
    startedAt: now,
    endsAt: endsAt,
  );

  test('el tiempo gratis es de 30 minutos y avisa en los últimos 5', () {
    expect(SharedAudioAllowance.free, const Duration(minutes: 30));
    expect(SharedAudioAllowance.warnBefore, const Duration(minutes: 5));
  });

  test('sin final no hay límite ni aviso', () {
    expect(SharedAudioAllowance.remaining(share(), now), isNull);
    expect(SharedAudioAllowance.warning(share(), now), isFalse);
  });

  test('con final dice lo que queda, nunca negativo', () {
    final s = share(endsAt: now.add(const Duration(minutes: 12)));
    expect(SharedAudioAllowance.remaining(s, now), const Duration(minutes: 12));
    expect(
      SharedAudioAllowance.remaining(s, now.add(const Duration(hours: 1))),
      Duration.zero,
    );
  });

  test('avisa con 5 minutos o menos', () {
    final s = share(endsAt: now.add(const Duration(minutes: 5)));
    expect(SharedAudioAllowance.warning(s, now), isTrue);
    expect(
      SharedAudioAllowance.warning(s, now.subtract(const Duration(seconds: 1))),
      isFalse,
    );
  });
}
