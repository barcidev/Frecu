part of 'signaling_server_datasource.dart';

/// Audio compartido en el servidor: una persona a la vez y, sin Pro, el
/// tiempo gratis de la frecu.
extension _ShareArbiter on SignalingServerDataSource {
  /// Deja compartir audio a una persona a la vez. Un `active: true` sin
  /// nadie compartiendo, o de quien ya comparte, se guarda y se reparte; de
  /// otra persona no se reparte: a ella se le devuelve el vigente. Un
  /// `active: false` solo cuenta de quien comparte.
  ///
  /// Sin Pro, cuenta el tiempo compartido de la frecu: cada `share_audio`
  /// repartido lleva `left` (también de vuelta a quien comparte) y, al
  /// acabarse, se corta para todos con `active: false` y `left: 0`. A quien
  /// pida compartir sin tiempo se le devuelve ese mismo aviso.
  void _arbitrateShare(String from, SignalingShareAudioMessage message) {
    final current = _sharing;
    if (current != null && current.peerId != from) {
      if (message.active) _sendToPeer(from, current);
      return;
    }
    if (!message.active) {
      if (current == null) return;
      _closeShareTime();
      _sharing = null;
      _echo(message, from, message.copyWith(peerId: from, left: null));
      return;
    }
    final left = _shareLeft();
    if (left == Duration.zero) {
      if (current != null) _closeShareTime();
      _sharing = null;
      final over = _shareOver(from);
      if (current != null) _broadcast(over, excludePeerId: from);
      _sendToPeer(from, over);
      return;
    }
    _shareSince ??= _clock();
    final stamped = message.copyWith(peerId: from, left: left?.inSeconds);
    _sharing = stamped;
    _scheduleShareLimit(left);
    _echo(message, from, stamped);
    if (left != null) _sendToPeer(from, stamped);
  }

  /// Lo que queda del audio compartido gratis de la frecu, o nulo sin
  /// límite.
  Duration? _shareLeft() {
    if (_unlimitedShare()) return null;
    final since = _shareSince;
    final running = since == null ? Duration.zero : _clock().difference(since);
    final left = freeShare - (_shareUsed + running);
    return left.isNegative ? Duration.zero : left;
  }

  void _scheduleShareLimit(Duration? left) {
    _shareLimit?.cancel();
    _shareLimit = left == null ? null : Timer(left, _onShareLimit);
  }

  /// Se acabó el tiempo gratis: si sigue sin Pro, corta para todos; si
  /// mientras tanto pasó a Pro, reparte el `share_audio` sin límite.
  void _onShareLimit() {
    _shareLimit = null;
    final sharing = _sharing;
    if (sharing == null) return;
    if (_unlimitedShare()) {
      final unlimited = sharing.copyWith(left: null);
      _sharing = unlimited;
      _broadcast(unlimited);
      return;
    }
    _closeShareTime();
    _sharing = null;
    final over = _shareOver(sharing.peerId);
    _messagesController.add(over);
    _broadcast(over);
  }

  SignalingShareAudioMessage _shareOver(String peerId) =>
      SignalingMessage.shareAudio(peerId: peerId, active: false, left: 0)
          as SignalingShareAudioMessage;

  /// Suma el tramo en curso al tiempo usado y deja de contar.
  void _closeShareTime() {
    _shareLimit?.cancel();
    _shareLimit = null;
    final since = _shareSince;
    if (since == null) return;
    _shareUsed += _clock().difference(since);
    _shareSince = null;
  }
}
