part of 'voice_repository_impl.dart';

/// Habla propia: qué ve la frecu, el anuncio del estado y la voz detectada
/// en micrófono abierto.
extension _Talk on VoiceRepositoryImpl {
  /// Habla propia que ve la frecu: en PTT mientras se transmite; en
  /// micrófono abierto, mientras se oye la voz.
  bool get _speaking =>
      _isTalking && (_talkMode == TalkMode.pushToTalk || _voice.isActive);

  /// Avisa a la frecu del estado propio (al entrar alguien, o al volver).
  void _announce() {
    _peerConnection.announceTalkState(
      speaking: _speaking,
      muted: _talkMode == TalkMode.openMic && !_isTalking,
    );
  }

  /// Escucha el nivel propio solo en micrófono abierto con el micrófono
  /// abierto; si no, la voz vuelve al silencio.
  void _syncVoiceActivity() {
    if (_isTalking && _talkMode == TalkMode.openMic) {
      _localLevelSubscription ??= _levels.watchLocal().listen(
        _voice.add,
        onError: VoiceRepositoryImpl._logStreamError,
      );
    } else {
      unawaited(_localLevelSubscription?.cancel());
      _localLevelSubscription = null;
      _voice.reset();
    }
    _emitVoiceDetected();
  }

  void _emitVoiceDetected() {
    final detected =
        _isTalking && _talkMode == TalkMode.openMic && _voice.isActive;
    if (detected == _voiceDetected) return;
    _voiceDetected = detected;
    VoiceRepositoryImpl._emit(_voiceDetectedController, detected);
  }

  /// En micrófono abierto, la voz que empieza o termina se anuncia.
  void _handleVoiceActivity(bool active) {
    _emitVoiceDetected();
    if (_meshPeerId != null && _isTalking && _talkMode == TalkMode.openMic) {
      _peerConnection.announceTalkState(speaking: active);
    }
  }
}
