import 'package:freezed_annotation/freezed_annotation.dart';

part 'audio_share.freezed.dart';

/// Audio del teléfono que alguien comparte con la frecu: una persona a la
/// vez.
@freezed
abstract class AudioShare with _$AudioShare {
  /// Comparte [sharerId] desde [startedAt] (reloj de este teléfono); [mine]
  /// si es este teléfono. Con [endsAt] (mismo reloj) se acaba ahí el tiempo
  /// gratis de la frecu; nulo, sin límite.
  const factory AudioShare({
    required String sharerId,
    required bool mine,
    required DateTime startedAt,
    DateTime? endsAt,
  }) = _AudioShare;
}
