part of 'room_repository_impl.dart';

/// Reconexión de un invitado que perdió el socket y plan de caída de la
/// frecu con traspaso.
extension _Reconnection on RoomRepositoryImpl {
  void _handleClientConnectionChange(bool isConnected) {
    if (isConnected || !_canReconnect) return;
    final session = _session;
    // Un solo bucle de reconexión por sesión.
    if (_reconnectSession == session) return;
    _reconnectSession = session;
    unawaited(
      _reconnect(session).whenComplete(() {
        if (_reconnectSession == session) _reconnectSession = null;
      }),
    );
  }

  bool _stillReconnecting(int session) => session == _session && _canReconnect;

  Future<void> _reconnect(int session) async {
    while (true) {
      final again = await _reconnectPass(session);
      if (again == null) return;
      if (!again) break;
      if (!_stillReconnecting(session)) return;
      AppLogger.w('Cloud unreachable: the guest keeps reconnecting');
    }
    if (_stillReconnecting(session)) _giveUp();
  }

  /// Una pasada de reintentos (o del plan de caída): nulo si volvió, si
  /// tomó la frecu o si ya no hay que seguir; `true` si se agotó sin
  /// alcanzar la nube (el plan vuelve a empezar, primero con el anfitrión,
  /// hasta que vuelva la red) y `false` si se agotó y hay que rendirse.
  Future<bool?> _reconnectPass(int session) async {
    final plan = _failoverPlan();
    // Por internet, la nube debe alcanzarse durante toda la pasada del plan
    // para tomar la frecu.
    final reach = plan != null && plan.internet
        ? _CloudPass(_cloudReachable)
        : null;
    var exhausted = false;
    await _rejoin.run(
      active: () => _stillReconnecting(session),
      onWaiting: _onReconnectWait,
      waits: plan?.waits,
      // Fuera de la vista (p. ej. con la pantalla apagada) no se rinde.
      keepTrying: plan == null ? _keepReconnecting : null,
      attempt: (attempt) => plan == null
          ? _attemptRejoin(session, attempt)
          : _failoverAttempt(session, plan, attempt, reach),
      onGiveUp: () => exhausted = true,
    );
    if (!exhausted || !_stillReconnecting(session)) return null;
    return reach != null && await reach.missed();
  }

  /// Cuenta la espera de la reconexión en el estado y en la notificación.
  void _onReconnectWait(Duration retryIn, int attempt) {
    if (_following) {
      if (_status != const RoomStatus.connecting()) {
        _setStatus(const RoomStatus.connecting());
      }
      return;
    }
    _setStatus(RoomStatus.reconnecting(retryIn: retryIn, attempt: attempt));
    if (retryIn == Duration.zero) return;
    unawaited(
      _foregroundService.updateNotification(
        roomName: _roomName,
        status: ForegroundStatus.reconnecting,
      ),
    );
  }

  /// Plan de caída si el anfitrión de una frecu con traspaso (local o por
  /// internet) dejó de responder; nulo para reconectar como siempre (otra
  /// frecu, sin sucesión o siguiendo un `host_handover`).
  FailoverPlan? _failoverPlan() {
    final state = _succession.current;
    final me = _localParticipantId;
    if (_following || state == null || me == null) return null;
    if (!state.handover) return null;
    final host = _participants.where((p) => p.isHost).firstOrNull?.id;
    final lost = host ?? state.order.firstOrNull;
    if (lost == null || lost == me) return null;
    return FailoverPlan(
      state: state,
      lostHost: lost,
      me: me,
      base: _rejoin.baseDelay,
    );
  }

  /// Un paso del plan de caída; `true` si volvió, si tomó la frecu o si ya
  /// no hay que seguir.
  Future<bool> _failoverAttempt(
    int session,
    FailoverPlan plan,
    int attempt,
    _CloudPass? reach,
  ) async {
    final target = _target;
    if (target == null) return true;
    switch (plan.steps[attempt - 1]) {
      case FailoverRetryHost():
        return _attemptRejoin(session, attempt);
      case FailoverFollow(:final member):
        _takeover.previousHost = plan.lostHostName;
        _target = target.toward(
          member.address ?? '',
          peerId: _localParticipantId,
          pin: member.pin,
        );
        return _attemptRejoin(session, attempt);
      case FailoverTake():
        return _failoverTake(session, plan, target, reach);
    }
  }

  /// El paso de tomar la frecu: sin red (y, por internet, sin alcanzar la
  /// nube en toda la pasada) no la toma y sigue reconectando.
  Future<bool> _failoverTake(
    int session,
    FailoverPlan plan,
    _JoinTarget target,
    _CloudPass? reach,
  ) async {
    final address = plan.internet ? '' : plan.myAddress;
    if (address == null) return false;
    if (!await _rejoin.networkUp()) {
      reach?.miss();
      return false;
    }
    if (reach != null && !await reach.allowsTake()) return false;
    if (!_stillReconnecting(session)) return true;
    _takeover.previousHost = plan.lostHostName;
    unawaited(
      _takeOver(
        session,
        state: plan.state,
        term: plan.state.term + 1,
        address: address,
        previousHostId: plan.lostHost,
        target: target,
        reason: HostChangeReason.lost,
      ),
    );
    return true;
  }

  /// Un intento de volver a la frecu; `true` si volvió o si ya no hay que
  /// seguir intentando.
  Future<bool> _attemptRejoin(int session, int attempt) async {
    final target = _target;
    if (target == null) return true;
    try {
      await _client.connect(target.uri, pin: target.pin);
      if (!_stillReconnecting(session)) return true;
      // Sin huella conocida (TOFU), la que vio queda para después.
      if (identical(_target, target)) {
        _target = target.withPin(_client.serverPin);
      }

      final welcome = Completer<Result<Room>>();
      _listen(
        session,
        welcome: welcome,
        rejoin: true,
        accessCode: target.accessCode,
        hostAddress: target.host,
        port: target.port,
      );
      _client.send(
        SignalingMessage.join(
          displayName: target.displayName,
          accessCode: target.accessCode,
          // Con su id y su sessionToken vuelve a su lugar, que el anfitrión
          // le guarda mientras reconecta; si ya no lo tiene, recibe uno nuevo.
          peerId: target.peerId ?? _localParticipantId,
          term: _succession.current?.term,
          sessionToken: _sessionToken,
          pin: _identity?.pin,
        ),
      );
      final result = await welcome.future.timeout(
        rejoinWelcomeTimeout,
        onTimeout: () => const Result.failure(Failure.hostUnreachable()),
      );
      if (result.isSuccess || !_stillReconnecting(session)) return true;
      // Sin welcome a tiempo: se suelta ese socket antes del próximo intento.
      await _client.disconnect();
      return false;
    } on Object catch (e) {
      AppLogger.w('Reconnect attempt $attempt failed: $e');
      return !_stillReconnecting(session);
    }
  }

  /// Se agotaron los intentos: la frecu queda cerrada sin anfitrión.
  void _giveUp() {
    _isClosed = true;
    _joined = false;
    _localParticipantId = null;
    unawaited(_foregroundService.stopService());
    unawaited(_clientSubscription?.cancel());
    _clientSubscription = null;
    unawaited(_client.disconnect());
    _setStatus(const RoomStatus.closed(reason: 'host_unreachable'));
    _succession.update(null);
    _setParticipants(const []);
  }
}

/// Alcance de la nube durante una pasada del plan de caída de una frecu
/// por internet: se consulta al empezarla y antes de tomar la frecu. Si
/// faltó en algún momento, los reintentos al anfitrión pudieron fallar por
/// la red y no prueban que se cayó: no se toma y la pasada se repite.
class _CloudPass {
  _CloudPass(this._check) : _atStart = _check();

  final Future<bool> Function() _check;
  final Future<bool> _atStart;
  bool _missed = false;

  /// Faltó la red en esta pasada.
  void miss() => _missed = true;

  /// La nube se alcanzó al empezar la pasada y se alcanza ahora.
  Future<bool> allowsTake() async {
    final ok = await _atStart && await _check();
    if (!ok) _missed = true;
    return ok;
  }

  /// En esta pasada no se alcanzó la nube en algún momento.
  Future<bool> missed() async => _missed || !await _atStart;
}

/// Frecu a la que volver al reconectar.
class _JoinTarget {
  const _JoinTarget({
    required this.uri,
    required this.host,
    required this.port,
    required this.accessCode,
    required this.displayName,
    this.peerId,
    this.pin,
  });

  final Uri uri;
  final String host;
  final int port;
  final String accessCode;
  final String displayName;

  /// Huella del certificado TLS del servidor local de [host]: solo acepta
  /// ese. Nula por internet o si aún no la conoce (TOFU).
  final String? pin;

  /// La misma frecu con la huella [pin], si aún no tenía.
  _JoinTarget withPin(String? pin) => pin == null || this.pin != null
      ? this
      : _JoinTarget(
          uri: uri,
          host: host,
          port: port,
          accessCode: accessCode,
          displayName: displayName,
          peerId: peerId,
          pin: pin,
        );

  /// Lugar al que volver (su mismo id) en la frecu que tomó otro
  /// anfitrión; nulo para volver con un id nuevo.
  final String? peerId;

  /// La misma frecu en el servidor de quien la tomó, en [host] (y en
  /// [port], si cambia), con el certificado de huella [pin]. Sin [host]
  /// (por internet), el mismo socket de invitado.
  _JoinTarget toward(String host, {int? port, String? peerId, String? pin}) =>
      host.isEmpty
      ? _JoinTarget(
          uri: uri,
          host: this.host,
          port: this.port,
          accessCode: accessCode,
          displayName: displayName,
          peerId: peerId,
          pin: this.pin,
        )
      : _JoinTarget(
          uri: RoomRepositoryImpl._localUri(host, port ?? this.port),
          host: host,
          port: port ?? this.port,
          accessCode: accessCode,
          displayName: displayName,
          peerId: peerId,
          pin: pin,
        );
}
