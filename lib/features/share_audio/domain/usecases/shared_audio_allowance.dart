import 'package:frecu/features/share_audio/domain/entities/audio_share.dart';

/// Tiempo de audio compartido gratis por frecu: lo suman todas las personas
/// que comparten. Si quien abrió la frecu tiene Pro, no hay límite.
abstract final class SharedAudioAllowance {
  /// Audio compartido gratis en cada frecu.
  static const Duration free = Duration(minutes: 30);

  /// Antes del final, el tiempo restante se marca como aviso.
  static const Duration warnBefore = Duration(minutes: 5);

  /// Lo que queda de tiempo gratis de [share] en [now], nunca negativo; nulo
  /// si no tiene límite.
  static Duration? remaining(AudioShare share, DateTime now) {
    final endsAt = share.endsAt;
    if (endsAt == null) return null;
    final left = endsAt.difference(now);
    return left.isNegative ? Duration.zero : left;
  }

  /// Si en [now] queda poco del tiempo gratis de [share].
  static bool warning(AudioShare share, DateTime now) {
    final left = remaining(share, now);
    return left != null && left <= warnBefore;
  }
}
