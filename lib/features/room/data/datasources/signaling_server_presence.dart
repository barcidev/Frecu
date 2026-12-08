part of 'signaling_server_datasource.dart';

/// Presencia en el servidor: el vigilante de latidos, el lugar guardado
/// mientras alguien reconecta y la salida de quien se va.
extension _Presence on SignalingServerDataSource {
  void _startWatchdog() {
    _watchdogTimer?.cancel();
    _watchdogTimer = Timer.periodic(watchdogInterval, (_) {
      _checkPeerTimeouts();
    });
  }

  void _checkPeerTimeouts() {
    if (!isRunning) return;
    final now = DateTime.now();
    final expiredPeers = <String>[];

    for (final entry in _peerLastSeen.entries) {
      final participant = _participants[entry.key];
      if (participant == null || participant.isHost) continue;

      if (now.difference(entry.value) > peerTimeout) {
        expiredPeers.add(entry.key);
      }
    }

    for (final peerId in expiredPeers) {
      AppLogger.w('Peer $peerId timed out due to heartbeat inactivity');
      final channel = _clientChannels[peerId];
      _peerDropped(peerId);
      unawaited(channel?.close());
    }
  }

  /// [peerId] perdió el socket ([channel], si sigue siendo el suyo): a un
  /// invitado se le guarda el lugar [seatHold], sin `peer_left`, mientras
  /// reconecta; si no vuelve, sale. El anfitrión, o sin espera, sale ya.
  void _peerDropped(String peerId, {SignalingConnection? channel}) {
    if (channel != null && !identical(_clientChannels[peerId], channel)) {
      return;
    }
    final participant = _participants[peerId];
    if (participant == null ||
        participant.isHost ||
        _seats.contains(peerId) ||
        seatHold <= Duration.zero) {
      _handlePeerLeft(peerId, channel: channel);
      return;
    }
    AppLogger.i('Holding the seat of $peerId while it reconnects');
    _clientChannels.remove(peerId);
    _peerLastSeen.remove(peerId);
    _held.remove(peerId)?.cancel();
    _held[peerId] = Timer(seatHold, () {
      _held.remove(peerId);
      _handlePeerLeft(peerId);
    });
  }

  /// Saca a [peerId]; con [channel], solo si ese sigue siendo su socket.
  void _handlePeerLeft(String peerId, {SignalingConnection? channel}) {
    if (channel != null && !identical(_clientChannels[peerId], channel)) {
      return;
    }
    _held.remove(peerId)?.cancel();
    _clientChannels.remove(peerId);
    _peerLastSeen.remove(peerId);
    _messageTimestamps.remove(peerId);
    _lastQuickMessage.remove(peerId);
    _lastSosMessage.remove(peerId);
    _sessionTokens.remove(peerId);
    _seats.remove(peerId);
    if (_sharing?.peerId == peerId) {
      _closeShareTime();
      _sharing = null;
    }
    final removed = _participants.remove(peerId);
    if (removed != null) {
      AppLogger.i('Peer left room: $peerId');
      _broadcast(SignalingMessage.peerLeft(peerId: peerId));
      succession.remove(peerId);
      _broadcastSuccession();
    }
  }
}
