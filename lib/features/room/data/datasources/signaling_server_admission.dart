part of 'signaling_server_datasource.dart';

/// Admisión en el servidor: el `join` con su código, su lugar y su sesión,
/// la respuesta a otro anfitrión que pregunta por la frecu y el rechazo.
extension _Admission on SignalingServerDataSource {
  String? _processJoin(SignalingConnection channel, SignalingJoinMessage join) {
    final normalized = _prepareJoin(channel, join);
    if (normalized == null) return null;
    final seat = _seats.contains(normalized.peerId) ? normalized.peerId : null;
    final held = _heldSeat(normalized);
    if (!_admits(
      channel,
      normalized,
      returning: seat != null || held != null,
      vouched: held != null || _vouchedSeat(channel, seat),
    )) {
      return null;
    }
    final peerId = seat ?? held ?? 'peer_${++_peerCounter}';
    final participant = _buildParticipant(peerId, normalized, channel);
    _completeJoin(
      channel,
      participant,
      seat: seat,
      held: held,
      pin: normalized.pin,
    );
    AppLogger.step(
      'server: join admitted remote=${participant.remote} '
      'returning=${seat != null || held != null}',
    );
    return peerId;
  }

  /// Suma a [participant] a la sucesión con su IPv4 local ([address]).
  /// Quien entra desde el navegador nunca recibe la frecu: no se suma, así
  /// que no se sugiere ni se le espera en una caída.
  void _enlist(Participant participant, {String? address, String? pin}) {
    if (participant.web) return;
    succession.add(
      participant,
      address: address,
      pin: address != null && TlsPin.isValid(pin) ? pin : null,
    );
  }

  /// Sienta a [participant] con su socket [channel]. Si vuelve a su lugar
  /// guardado antes de que se notara su caída, cierra el socket viejo.
  void _seat(Participant participant, SignalingConnection channel) {
    final peerId = participant.id;
    _seats.remove(peerId);
    _held.remove(peerId)?.cancel();
    final stale = _clientChannels[peerId];
    _participants[peerId] = participant;
    _clientChannels[peerId] = channel;
    _peerLastSeen[peerId] = DateTime.now();
    if (stale != null && !identical(stale, channel)) {
      unawaited(stale.close());
    }
  }

  /// Avisa a los demás que entró [participant]. Quien vuelve a su lugar
  /// heredado ya está en sus listas: solo se avisa si es el anfitrión, y a
  /// él se le dice quién lleva ahora la frecu.
  void _announceJoin(
    SignalingConnection channel,
    Participant participant, {
    required bool returning,
  }) {
    if (!returning || participant.isHost) {
      _broadcast(
        SignalingMessage.peerJoined(participant: participant),
        excludePeerId: participant.id,
      );
    }
    final taken = _taken;
    if (!returning || participant.isHost || taken == null) return;
    _sendToChannel(
      channel,
      SignalingMessage.hostChanged(
        host: taken.host,
        term: succession.term,
        reason: taken.reason,
      ),
    );
  }

  /// Si el `join` puede entrar: misma versión, sin bloqueo, código correcto
  /// y lugar libre (quien vuelve a su lugar heredado ya lo tiene). Si no,
  /// lo rechaza.
  ///
  /// [vouched]: vuelve a su lugar con su `sessionToken`, o a su lugar
  /// heredado desde su misma IP, o es este teléfono (loopback): no lo
  /// detiene la pausa de la frecu por códigos incorrectos.
  bool _admits(
    SignalingConnection channel,
    SignalingJoinMessage join, {
    required bool returning,
    bool vouched = false,
  }) {
    if (join.protocolVersion != signalingProtocolVersion) {
      _reject(channel, RejectReason.versionMismatch);
      return false;
    }
    if (!_codeAccepted(
      channel,
      join.accessCode,
      returning: vouched || _isLoopback(channel),
    )) {
      return false;
    }
    final term = join.term;
    if (term != null && term > succession.term) {
      _reject(channel, RejectReason.staleTerm);
      return false;
    }
    if (!returning &&
        _participants.length >= NetworkConstants.maxParticipants) {
      _reject(channel, RejectReason.roomFull);
      return false;
    }
    return true;
  }

  /// Sin bloqueo y con el código correcto; si no, rechaza y cuenta el
  /// intento.
  bool _codeAccepted(
    SignalingConnection channel,
    String accessCode, {
    bool returning = false,
  }) {
    if (_codes.admits(
      channel.remoteKey,
      accessCode,
      expected: _accessCode,
      returning: returning,
    )) {
      return true;
    }
    _reject(channel, RejectReason.invalidAccessCode);
    return false;
  }

  /// Si [channel] es este mismo teléfono: el anfitrión se une a su propio
  /// servidor por loopback.
  static bool _isLoopback(SignalingConnection channel) {
    if (channel.remote) return false;
    final address = InternetAddress.tryParse(channel.remoteKey ?? '');
    return address != null && address.isLoopback;
  }

  /// Si quien vuelve al lugar heredado [seat] llega desde la IP que tenía en
  /// la sucesión: así no lo detiene la pausa por códigos incorrectos.
  bool _vouchedSeat(SignalingConnection channel, String? seat) {
    if (seat == null || channel.remote) return false;
    final address = channel.remoteKey;
    if (address == null) return false;
    return _taken?.seats.any(
          (member) => member.id == seat && member.address == address,
        ) ??
        false;
  }

  /// Responde a otro anfitrión que pregunta por esta frecu con su turno y su
  /// id, y si su turno gana, lo avisa en [onRival]. Solo en la red local y
  /// con el código correcto.
  void _answerProbe(
    SignalingConnection channel,
    SignalingHostProbeMessage probe,
  ) {
    final host =
        _participants.values.where((p) => p.isHost).firstOrNull?.id ??
        _taken?.host;
    final address = channel.remoteKey;
    if (channel.remote ||
        host == null ||
        address == null ||
        !succession.knowsAddress(address) ||
        !HostRival.isValidPort(probe.port)) {
      unawaited(channel.close());
      return;
    }
    if (!_codeAccepted(channel, probe.accessCode)) return;
    _sendToChannel(
      channel,
      SignalingMessage.hostProbe(
        accessCode: _accessCode,
        term: succession.term,
        host: host,
        port: port,
      ),
    );
    unawaited(channel.close());
    final rival = HostRival.challenging(
      probe,
      address: address,
      term: succession.term,
      host: host,
      // La huella de quien pregunta, por su id; si no, la de su IP.
      pin: succession.pinOf(probe.host) ?? succession.pinAt(address),
    );
    if (rival != null) onRival?.call(rival);
  }

  void _reject(SignalingConnection channel, String reason) {
    AppLogger.step('server: join rejected $reason');
    final rejected = SignalingMessage.rejected(reason: reason);
    _messagesController.add(rejected);
    _sendToChannel(channel, rejected);
    unawaited(channel.close());
  }

  /// El lugar guardado al que vuelve [join]: su `peerId`, de un invitado
  /// que perdió el socket (o cuya caída aún no se notó), con el mismo
  /// nombre. Nulo sin espera ([seatHold] en cero) o si no lo es.
  String? _heldSeat(SignalingJoinMessage join) {
    final peerId = join.peerId;
    if (peerId == null || seatHold <= Duration.zero) return null;
    final participant = _participants[peerId];
    if (participant == null || participant.isHost) return null;
    if (participant.displayName != join.displayName) return null;
    if (_seats.contains(peerId)) return null;
    if (!_matchesSessionToken(peerId, join.sessionToken)) return null;
    final known =
        _held.containsKey(peerId) || _clientChannels.containsKey(peerId);
    return known ? peerId : null;
  }

  bool _matchesSessionToken(String peerId, String? provided) {
    final expected = _sessionTokens[peerId];
    return expected != null &&
        provided != null &&
        constantTimeStringEquals(provided, expected);
  }
}
