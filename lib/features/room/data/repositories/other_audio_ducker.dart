import 'dart:async';

import 'package:frecu/core/logging/app_logger.dart';

/// Cuánto se espera tras la última voz antes de devolver a las demás apps su
/// volumen, para que voces cortas seguidas no las hagan subir y bajar.
const Duration otherAudioReleaseDelay = Duration(seconds: 1);

/// Baja a las demás apps (música, navegación) solo mientras suena una voz de
/// la frecu: pide bajarlas una vez al empezar la primera voz y las suelta
/// [otherAudioReleaseDelay] después de la última. Las peticiones se encadenan
/// para que pedir y soltar no se crucen; un fallo solo se registra.
class OtherAudioDucker {
  /// Crea el control con la función que baja ([_duck] con `true`) o suelta
  /// las demás apps y la espera antes de soltarlas.
  OtherAudioDucker(this._duck, {Duration release = otherAudioReleaseDelay})
    : _releaseDelay = release;

  final Future<void> Function(bool duck) _duck;
  final Duration _releaseDelay;

  bool _ducked = false;
  Timer? _releaseTimer;
  Future<void> _pending = Future<void>.value();

  /// Con [voice], baja a las demás apps (si no lo estaban) y cancela una
  /// espera para soltarlas; sin voz, las suelta tras la espera.
  void update(bool voice) {
    if (voice) {
      _releaseTimer?.cancel();
      _releaseTimer = null;
      if (!_ducked) unawaited(_set(true));
      return;
    }
    if (!_ducked || _releaseTimer != null) return;
    _releaseTimer = Timer(_releaseDelay, () {
      _releaseTimer = null;
      unawaited(_set(false));
    });
  }

  /// Las suelta enseguida (al salir de la frecu) sin dejar espera pendiente.
  Future<void> release() async {
    _releaseTimer?.cancel();
    _releaseTimer = null;
    if (_ducked) await _set(false);
    await _pending;
  }

  Future<void> _set(bool duck) {
    _ducked = duck;
    return _pending = _pending.then((_) async {
      try {
        await _duck(duck);
      } on Object catch (e) {
        AppLogger.w('Failed to ${duck ? 'duck' : 'release'} other apps: $e');
      }
    });
  }
}
