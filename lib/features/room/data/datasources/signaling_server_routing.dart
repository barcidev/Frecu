part of 'signaling_server_datasource.dart';

/// Enrutado de lo que llega al servidor: antes del `join` solo se atiende
/// el `join` o un `host_probe`; después, se reenvía con el id de quien lo
/// mandó.
extension _Routing on SignalingServerDataSource {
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
        SignalingQuickMessage() => _echo(
          message,
          from,
          message.copyWith(peerId: from),
        ),
        SignalingPositionMessage() => _echo(
          message,
          from,
          message.copyWith(peerId: from),
        ),
        _ => null,
      };

  /// Deja compartir audio a una persona a la vez. Un `active: true` sin
  /// nadie compartiendo, o de quien ya comparte, se guarda y se reparte; de
  /// otra persona no se reparte: a ella se le devuelve el vigente. Un
  /// `active: false` solo cuenta de quien comparte.
  void _arbitrateShare(String from, SignalingShareAudioMessage message) {
    final current = _sharing;
    final stamped = message.copyWith(peerId: from);
    if (current != null && current.peerId != from) {
      if (message.active) _sendToPeer(from, current);
      return;
    }
    if (!message.active && current == null) return;
    _sharing = message.active ? stamped : null;
    _echo(message, from, stamped);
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

  /// Reparte a todos la sucesión y el estado de la frecu; a los invitados web
  /// les omite `hostSecret`.
  void _broadcastSuccession() {
    final fullState = succession.snapshot(
      name: _roomName ?? '',
      accessCode: _accessCode,
      note: _note,
    );
    final appPayload = jsonEncode(
      SignalingMessage.roomState(state: fullState).toJson(),
    );
    String? webPayload;
    final snapshot = Map<String, SignalingConnection>.from(_clientChannels);
    for (final entry in snapshot.entries) {
      final isWeb = _participants[entry.key]?.web ?? false;
      final payload = isWeb && fullState.hostSecret != null
          ? (webPayload ??= jsonEncode(
              SignalingMessage.roomState(
                state: fullState.copyWith(hostSecret: null),
              ).toJson(),
            ))
          : appPayload;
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
