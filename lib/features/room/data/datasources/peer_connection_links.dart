part of 'peer_connection_datasource.dart';

/// Estado de cada enlace de la malla: su espera mientras conecta o
/// reconecta y, en el lado que lidera el par, el reintento del enlace caído.
extension _Links on PeerConnectionDataSource {
  /// Mientras el enlace con [peerId] está conectando o reconectando corre su
  /// espera ([linkWaitLimit]); cualquier otro estado la cancela. Conectado
  /// reinicia la cuenta de intentos; caído programa el siguiente.
  void _setLink(String peerId, PeerConnectionState state) {
    if (_isWaiting(state)) {
      _linkTimers[peerId] ??= Timer(linkWaitLimit, () => _linkTimedOut(peerId));
    } else {
      _linkTimers.remove(peerId)?.cancel();
    }
    if (state == PeerConnectionState.connected) {
      _relinkTimers.remove(peerId)?.cancel();
      _relinks.remove(peerId);
    }
    if (state == PeerConnectionState.disconnected) _scheduleRelink(peerId);
    if (_links[peerId] == state) return;
    _links[peerId] = state;
    _emitLinks();
  }

  /// El enlace con [peerId] no conectó a tiempo: sin ruta de voz (p. ej. ICE
  /// sin pares) se quedaría «conectando» para siempre y bloquearía la frecu.
  void _linkTimedOut(String peerId) {
    _linkTimers.remove(peerId);
    if (!_isWaiting(_links[peerId])) return;
    AppLogger.w('Voice link with $peerId did not connect in $linkWaitLimit');
    _links[peerId] = PeerConnectionState.disconnected;
    _emitLinks();
    _scheduleRelink(peerId);
  }

  /// Si este teléfono lidera el par y [peerId] sigue en la malla, programa
  /// el siguiente intento de rehacer su enlace caído, hasta el tope.
  void _scheduleRelink(String peerId) {
    if (!_leads(peerId) || !_peerConnections.containsKey(peerId)) return;
    if (_relinkTimers.containsKey(peerId)) return;
    final attempt = _relinks[peerId] ?? 0;
    if (attempt >= relinkDelays.length) {
      AppLogger.w('Voice link with $peerId still down after $attempt retries');
      return;
    }
    _relinkTimers[peerId] = Timer(relinkDelays[attempt], () => _relink(peerId));
  }

  /// Rehace el enlace con [peerId] con una oferta nueva si sigue caído; el
  /// otro lado cierra el viejo y responde con uno nuevo.
  void _relink(String peerId) {
    _relinkTimers.remove(peerId);
    if (_links[peerId] != PeerConnectionState.disconnected ||
        !_peerConnections.containsKey(peerId)) {
      return;
    }
    final attempt = (_relinks[peerId] ?? 0) + 1;
    AppLogger.i('Relinking voice with $peerId (attempt $attempt)');
    _closePeer(peerId);
    _relinks[peerId] = attempt;
    unawaited(connectToPeer(peerId));
  }

  /// Este teléfono lidera el par con [peerId]: el de id menor.
  bool _leads(String peerId) =>
      _localPeerId.isNotEmpty && _localPeerId.compareTo(peerId) < 0;

  void _emitLinks() {
    if (!_linksController.isClosed) {
      _linksController.add(Map.unmodifiable(_links));
    }
  }
}

bool _isWaiting(PeerConnectionState? state) =>
    state == PeerConnectionState.connecting ||
    state == PeerConnectionState.reconnecting;
