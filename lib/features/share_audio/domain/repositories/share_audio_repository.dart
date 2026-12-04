import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/share_audio/domain/entities/audio_share.dart';

/// Audio del teléfono compartido con la frecu activa, en un enlace aparte de
/// la voz. Solo se comparte desde Android 10 o más; se oye en todos.
abstract interface class ShareAudioRepository {
  /// Si este teléfono puede compartir su audio.
  Future<bool> isSupported();

  /// Quién comparte en la frecu, o nulo; empieza con el valor actual.
  Stream<AudioShare?> watchShare();

  /// Nivel de la captura propia (0..1) mientras se comparte.
  Stream<double> watchLevel();

  /// Avisa cada vez que se acaba el audio compartido gratis de la frecu: con
  /// `true` si compartía este teléfono (ya dejó de captar).
  Stream<bool> watchLimitReached();

  /// Cuántas personas respondieron a la oferta propia mientras se comparte;
  /// empieza con el valor actual.
  Stream<int> watchListeners();

  /// Pide el permiso y empieza a compartir. Falla con
  /// `Failure.permissionDenied` si se canceló, y con `Failure.audio` si no
  /// se admite, si otra persona ya comparte o si no se pudo.
  Future<Result<void>> start();

  /// Deja de compartir y avisa a la frecu.
  Future<void> stop();

  /// Volumen (0..1) del audio compartido que se oye en este teléfono; no se
  /// envía a nadie.
  Future<void> setVolume(double volume);

  /// Silencia o activa el audio compartido que se oye en este teléfono; no
  /// se envía a nadie.
  Future<void> setMuted({required bool muted});
}
