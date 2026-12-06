part of 'signaling_server_datasource.dart';

/// Enrutado de lo que llega al servidor: antes del `join` solo se atiende
/// el `join` o un `host_probe`; después, se reenvía con el id de quien lo
/// mandó.
extension _Routing on SignalingServerDataSource {
  String? _onIncoming(
    SignalingConnection channel,
    String? assignedPeerId,
    Object? data,
  ) {
    if (data is! String || _exceedsMessageBytes(data)) {
      _unjoined.remove(channel)?.cancel();
      unawaited(channel.close());
      return assignedPeerId;
    }
    final message = SignalingMessage.tryDecode(data);
    if (message == null) return assignedPeerId;
    if (assignedPeerId == null) {
      final joinedId = _beforeJoin(channel, message);
      if (joinedId != null) _unjoined.remove(channel)?.cancel();
      return joinedId;
    }
    if (!identical(_clientChannels[assignedPeerId], channel)) {
      return assignedPeerId;
    }
    _peerLastSeen[assignedPeerId] = DateTime.now();
    if (_allowSocketMessage(assignedPeerId)) {
      _routeFrom(assignedPeerId, message);
    }
    return assignedPeerId;
  }

  /// Si [data] pasa de [SignalingServerDataSource.maxMessageBytes] en UTF-8.
  /// Cada unidad UTF-16 ocupa de 1 a 3 bytes: solo se codifica si no lo
  /// decide el largo.
  static bool _exceedsMessageBytes(String data) {
    const max = SignalingServerDataSource.maxMessageBytes;
    if (data.length > max) return true;
    if (data.length * 3 <= max) return false;
    return utf8.encode(data).length > max;
  }

  void _onChannelEnded(SignalingConnection channel, String? assignedPeerId) {
    _unjoined.remove(channel)?.cancel();
    if (assignedPeerId != null) _peerDropped(assignedPeerId, channel: channel);
  }

  bool _allowSocketMessage(String peerId) {
    final now = _clock();
    final cutoff = now.subtract(const Duration(seconds: 1));
    final list = (_messageTimestamps[peerId] ??= [])
      ..removeWhere((at) => !at.isAfter(cutoff));
    if (list.length >= SignalingServerDataSource.maxMessagesPerSecond) {
      return false;
    }
    list.add(now);
    return true;
  }

  static String? _normalizeDisplayName(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final runes = trimmed.runes;
    if (runes.length <= SignalingServerDataSource.maxDisplayNameLength) {
      return trimmed;
    }
    final truncated = String.fromCharCodes(
      runes.take(SignalingServerDataSource.maxDisplayNameLength),
    ).trim();
    return truncated.isEmpty ? null : truncated;
  }

  SignalingJoinMessage? _prepareJoin(
    SignalingConnection channel,
    SignalingJoinMessage join,
  ) {
    final displayName = _normalizeDisplayName(join.displayName);
    if (displayName == null) {
      if (!channel.remote && _participants.isEmpty) {
        return join.displayName.isEmpty ? join : join.copyWith(displayName: '');
      }
      unawaited(channel.close());
      return null;
    }
    return displayName == join.displayName
        ? join
        : join.copyWith(displayName: displayName);
  }

  Participant _buildParticipant(
    String peerId,
    SignalingJoinMessage join,
    SignalingConnection channel,
  ) {
    final host = _taken?.host;
    final isHost = host == null ? _participants.isEmpty : peerId == host;
    return Participant(
      id: peerId,
      displayName: join.displayName,
      isHost: isHost,
      remote: channel.remote,
      ownsNetwork: isHost && hostOwnsNetwork,
      web: channel.web || join.client == JoinClient.web,
    );
  }

  static String _newSessionToken() {
    final rng = Random.secure();
    final buffer = StringBuffer();
    for (var i = 0; i < 16; i++) {
      buffer.write(rng.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }

  void _completeJoin(
    SignalingConnection channel,
    Participant participant, {
    required String? seat,
    required String? held,
    String? pin,
  }) {
    _seat(participant, channel);
    final token = _sessionTokens[participant.id] ??= _newSessionToken();
    _sendToChannel(
      channel,
      SignalingMessage.welcome(
        peerId: participant.id,
        participants: _participants.values.toList(),
        note: _note,
        roomName: _roomName,
        sessionToken: token,
      ),
    );
    channel.admit();
    if (held == null) {
      _announceJoin(channel, participant, returning: seat != null);
    }
    _enlist(
      participant,
      address: channel.remote ? null : channel.remoteKey,
      pin: pin,
    );
    _broadcastSuccession();
  }

  /// Enruta un mensaje de [from], que ya se unió, forzando su id como
  /// remitente.
  void _routeFrom(String from, SignalingMessage message) => switch (message) {
    SignalingOfferMessage() ||
    SignalingAnswerMessage() ||
    SignalingIceMessage() ||
    SignalingShareOfferMessage() ||
    SignalingShareAnswerMessage() ||
    SignalingShareIceMessage() => _routeDirect(from, message),
    SignalingTalkStateMessage() ||
    SignalingShareAudioMessage() ||
    SignalingQuickMessage() ||
    SignalingPositionMessage() => _routeToOthers(from, message),
    SignalingPingMessage() => _control(from, message),
    SignalingLeaveMessage() => _control(from, message),
    // Solo el anfitrión emite el resto; uno de un participante se ignora.
    // Cada mensaje va nombrado para que el compilador avise si llega uno
    // nuevo.
    SignalingJoinMessage() => null,
    SignalingWelcomeMessage() => null,
    SignalingRejectedMessage() => null,
    SignalingPeerJoinedMessage() => null,
    SignalingPeerLeftMessage() => null,
    SignalingPongMessage() => null,
    SignalingRoomStateMessage() => null,
    SignalingHostHandoverMessage() => null,
    SignalingHostProbeMessage() => null,
    SignalingHostChangedMessage() => null,
    SignalingRoomClosedMessage() => null,
  };

  /// Reenvía lo que va de [from] a una sola persona (la señalización de la
  /// voz y la del audio compartido), con su id como remitente.
  void _routeDirect(String from, SignalingMessage message) => switch (message) {
    SignalingOfferMessage(:final to) => _forward(
      message,
      from,
      to,
      message.copyWith(from: from),
    ),
    SignalingAnswerMessage(:final to) => _forward(
      message,
      from,
      to,
      message.copyWith(from: from),
    ),
    SignalingIceMessage(:final to) => _forward(
      message,
      from,
      to,
      message.copyWith(from: from),
    ),
    SignalingShareOfferMessage(:final to) => _forward(
      message,
      from,
      to,
      message.copyWith(from: from),
    ),
    SignalingShareAnswerMessage(:final to) => _forward(
      message,
      from,
      to,
      message.copyWith(from: from),
    ),
    SignalingShareIceMessage(:final to) => _forward(
      message,
      from,
      to,
      message.copyWith(from: from),
    ),
    _ => null,
  };

  /// Reparte lo de [from] a todos menos a quien lo envía, con su id como
  /// remitente.
  void _routeToOthers(String from, SignalingMessage message) =>
      switch (message) {
        SignalingTalkStateMessage() => _echo(
          message,
          from,
          message.copyWith(peerId: from),
        ),
        SignalingShareAudioMessage() => _arbitrateShare(from, message),
        SignalingQuickMessage() => _routeQuickMessage(from, message),
        SignalingPositionMessage() => _routePosition(from, message),
        _ => null,
      };

  void _routeQuickMessage(String from, SignalingQuickMessage message) {
    if (!_allowQuickMessage(from, message.kind)) return;
    _echo(message, from, message.copyWith(peerId: from));
  }

  bool _allowQuickMessage(String from, String kind) {
    final now = _clock();
    final isSos = kind == 'sos';
    final store = isSos ? _lastSosMessage : _lastQuickMessage;
    final cooldown = isSos
        ? SignalingServerDataSource.sosCooldown
        : SignalingServerDataSource.quickMessageCooldown;
    final last = store[from];
    if (last != null && now.difference(last) < cooldown) return false;
    store[from] = now;
    return true;
  }

  void _routePosition(String from, SignalingPositionMessage message) {
    if (!_isValidPosition(message.lat, message.lon)) return;
    _echo(message, from, message.copyWith(peerId: from));
  }

  static bool _isValidPosition(double? lat, double? lon) {
    if (lat == null && lon == null) return true;
    if (lat == null || lon == null) return false;
    return lat.isFinite &&
        lon.isFinite &&
        lat >= -90 &&
        lat <= 90 &&
        lon >= -180 &&
        lon <= 180;
  }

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

  /// Atiende lo que [from] le pide al servidor: un `ping` se responde con
  /// `pong`, y con `leave` sale al instante, sin guardarle el lugar.
  void _control(String from, SignalingMessage message) {
    if (message is SignalingPingMessage) {
      _sendToPeer(from, SignalingMessage.pong(timestamp: message.timestamp));
    } else if (message is SignalingLeaveMessage) {
      _handlePeerLeft(from);
    }
  }

  /// Avisa a este teléfono de [original] y lo reenvía de [from] a [to] como
  /// [stamped], con el id de quien lo mandó.
  void _forward(
    SignalingMessage original,
    String from,
    String to,
    SignalingMessage stamped,
  ) {
    _messagesController.add(original);
    _routeToPeer(from, to, stamped);
  }

  /// Avisa a este teléfono de [original] y lo reparte como [stamped] a todos
  /// menos a quien lo mandó ([from]).
  void _echo(SignalingMessage original, String from, SignalingMessage stamped) {
    _messagesController.add(original);
    _broadcast(stamped, excludePeerId: from);
  }

  /// Antes del `join` no se enruta nada: solo se atiende el `join`, que
  /// devuelve el id asignado, o una pregunta de `host_probe`. Cada mensaje
  /// va nombrado para que el compilador avise si llega uno nuevo.
  String? _beforeJoin(SignalingConnection channel, SignalingMessage message) =>
      switch (message) {
        SignalingJoinMessage() => _acceptJoin(channel, message),
        SignalingHostProbeMessage() => _probeBeforeJoin(channel, message),
        SignalingWelcomeMessage() => null,
        SignalingRejectedMessage() => null,
        SignalingPeerJoinedMessage() => null,
        SignalingPeerLeftMessage() => null,
        SignalingOfferMessage() => null,
        SignalingAnswerMessage() => null,
        SignalingIceMessage() => null,
        SignalingTalkStateMessage() => null,
        SignalingQuickMessage() => null,
        SignalingPositionMessage() => null,
        SignalingPingMessage() => null,
        SignalingPongMessage() => null,
        SignalingRoomStateMessage() => null,
        SignalingHostHandoverMessage() => null,
        SignalingHostChangedMessage() => null,
        SignalingRoomClosedMessage() => null,
        SignalingLeaveMessage() => null,
        SignalingShareAudioMessage() => null,
        SignalingShareOfferMessage() => null,
        SignalingShareAnswerMessage() => null,
        SignalingShareIceMessage() => null,
      };

  /// Avisa del [join] y lo procesa; devuelve el id asignado, si lo hay.
  String? _acceptJoin(SignalingConnection channel, SignalingJoinMessage join) {
    _messagesController.add(join);
    return _processJoin(channel, join);
  }

  /// Responde un `host_probe` antes del `join`: quien pregunta no recibe id.
  String? _probeBeforeJoin(
    SignalingConnection channel,
    SignalingHostProbeMessage probe,
  ) {
    _answerProbe(channel, probe);
    return null;
  }

  /// Reparte a todos la sucesión y el estado de la frecu: el `hostSecret`
  /// maestro solo llega al anfitrión; cada invitado de la app (no web) recibe
  /// exclusivamente su propio secreto de relevo; los invitados web no reciben
  /// ningún secreto.
  void _broadcastSuccession() {
    final fullState = succession.snapshot(
      name: _roomName ?? '',
      accessCode: _accessCode,
      note: _note,
    );
    final hasSecret = fullState.hostSecret != null;
    if (hasSecret) {
      onSuccessorHashesChanged?.call(succession.successorHashes);
    }
    final strippedPayload = jsonEncode(
      SignalingMessage.roomState(
        state: hasSecret ? fullState.copyWith(hostSecret: null) : fullState,
      ).toJson(),
    );
    final snapshot = Map<String, SignalingConnection>.from(_clientChannels);
    for (final entry in snapshot.entries) {
      final isWeb = _participants[entry.key]?.web ?? false;
      final peerSecret = (!hasSecret || isWeb)
          ? null
          : succession.secretFor(entry.key);
      final payload = peerSecret == null
          ? strippedPayload
          : jsonEncode(
              SignalingMessage.roomState(
                state: fullState.copyWith(hostSecret: peerSecret),
              ).toJson(),
            );
      _sendPayload(entry.key, entry.value, payload);
    }
  }

  void _routeToPeer(String from, String to, SignalingMessage message) {
    if (to == from) return;
    final targetChannel = _clientChannels[to];
    if (targetChannel != null) {
      _sendToChannel(targetChannel, message);
    } else {
      AppLogger.w('Target peer not found for routing: $to');
    }
  }

  void _sendToPeer(String peerId, SignalingMessage message) {
    final channel = _clientChannels[peerId];
    if (channel != null) {
      _sendToChannel(channel, message);
    }
  }

  void _sendToChannel(SignalingConnection channel, SignalingMessage message) {
    try {
      channel.send(jsonEncode(message.toJson()));
    } on Object catch (e) {
      AppLogger.w('Could not send signaling message: $e');
    }
  }

  void _broadcast(SignalingMessage message, {String? excludePeerId}) {
    final payload = jsonEncode(message.toJson());
    final snapshot = Map<String, SignalingConnection>.from(_clientChannels);
    for (final entry in snapshot.entries) {
      if (entry.key != excludePeerId) {
        _sendPayload(entry.key, entry.value, payload);
      }
    }
  }

  void _sendPayload(
    String peerId,
    SignalingConnection channel,
    String payload,
  ) {
    try {
      channel.send(payload);
    } on Object catch (e) {
      AppLogger.w('Could not broadcast to $peerId: $e');
    }
  }
}
