import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:frecu/core/constants/network_constants.dart';
import 'package:frecu/core/logging/app_logger.dart';
import 'package:frecu/core/network/tls_identity.dart';
import 'package:frecu/core/network/tls_sockets.dart';
import 'package:frecu/features/room/data/datasources/guarded_web_socket.dart';
import 'package:frecu/features/room/data/datasources/host_probe.dart';
import 'package:frecu/features/room/data/datasources/room_succession.dart';
import 'package:frecu/features/room/data/datasources/signaling_connection.dart';
import 'package:frecu/features/room/data/models/signaling_message.dart';
import 'package:frecu/features/room/domain/entities/participant.dart';
import 'package:frecu/features/room/domain/entities/room_note.dart';
import 'package:frecu/features/share_audio/domain/usecases/shared_audio_allowance.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;

export 'package:frecu/features/room/data/datasources/signaling_connection.dart'
    show RejectReason, SignalingConnection;

part 'signaling_server_routing.dart';

/// Servidor WebSocket de señalización para el anfitrión de la sala.
///
/// Solo enruta mensajes de sockets que hicieron `join` con el código
/// correcto; antes del `join` todo lo demás se ignora. El remitente de
/// `offer`, `answer`, `ice` y `talk_state` es siempre el id que el servidor
/// asignó al socket, nunca el que dice el mensaje. Tras [maxCodeAttempts]
/// códigos incorrectos desde la misma dirección, esa dirección queda
/// bloqueada durante [codeLockout]; tras 15 de cualquier dirección en 60 s,
/// la frecu entera no acepta `join` nuevos durante 30 s ([CodeGuard]).
class SignalingServerDataSource {
  /// Constructor con umbral de timeout, comprobación de watchdog y límite de
  /// intentos del código configurables.
  SignalingServerDataSource({
    Duration? peerTimeout,
    Duration? watchdogInterval,
    Duration? seatHold,
    this.maxCodeAttempts = 5,
    this.codeLockout = const Duration(minutes: 1),
    this.joinTimeout = const Duration(seconds: 10),
    this.tlsHandshakeTimeout = const Duration(seconds: 10),
    DateTime Function()? clock,
    bool Function()? unlimitedShare,
    this.freeShare = SharedAudioAllowance.free,
  }) : _configuredPeerTimeout = peerTimeout,
       _configuredWatchdogInterval = watchdogInterval,
       _configuredSeatHold = seatHold,
       _clock = clock ?? DateTime.now,
       _unlimitedShare = unlimitedShare ?? _always;

  static bool _always() => true;

  /// Máximo de conexiones simultáneas aceptadas sin completar `join`.
  static const int maxUnjoinedConnections = 16;

  /// Tamaño máximo de un mensaje recibido, en bytes UTF-8 (64 KB): en la
  /// red local se aplica al recibir, por las cabeceras de sus tramas, y el
  /// socket se cierra sin juntar el mensaje entero
  /// ([guardedWebSocketHandler]); por el relé, al llegar cada mensaje.
  static const int maxMessageBytes = 64 * 1024;

  /// Largo máximo permitido para `displayName` en runas Unicode.
  static const int maxDisplayNameLength = 20;

  /// Máximo de mensajes por segundo permitidos por socket autenticado.
  static const int maxMessagesPerSecond = 60;

  /// Espera mínima entre mensajes rápidos no SOS de un mismo participante.
  static const Duration quickMessageCooldown = Duration(seconds: 2);

  /// Espera mínima entre alertas SOS de un mismo participante.
  static const Duration sosCooldown = Duration(seconds: 10);

  final Duration? _configuredPeerTimeout;
  final Duration? _configuredWatchdogInterval;
  final Duration? _configuredSeatHold;
  final DateTime Function() _clock;

  /// Códigos incorrectos que se toleran desde una misma dirección.
  final int maxCodeAttempts;

  /// Tiempo que una dirección queda bloqueada tras agotar los intentos.
  final Duration codeLockout;

  /// Plazo de una conexión para enviar un `join` aceptado; si no lo hace,
  /// se cierra.
  final Duration joinTimeout;

  /// Plazo de una conexión para completar el apretón TLS; si no lo hace, se
  /// cierra ([TlsServerSocket]). Como mucho hay 16 apretones a la vez.
  final Duration tlsHandshakeTimeout;

  HttpServer? _server;

  /// Socket TLS que escucha bajo [_server]: `HttpServer.listenOn` no lo
  /// cierra al cerrarse.
  TlsServerSocket? _listener;
  String _accessCode = '';
  String? _roomName;
  int _peerCounter = 0;
  Timer? _watchdogTimer;
  RoomNote? _note;

  final Map<String, SignalingConnection> _clientChannels = {};

  /// Conexiones que aún no enviaron un `join` aceptado, con su plazo
  /// ([joinTimeout]).
  final Map<SignalingConnection, Timer> _unjoined = {};
  final Map<String, Participant> _participants = {};
  final Map<String, DateTime> _peerLastSeen = {};
  final Map<String, List<DateTime>> _messageTimestamps = {};
  final Map<String, DateTime> _lastQuickMessage = {};
  final Map<String, DateTime> _lastSosMessage = {};
  final Map<String, String> _sessionTokens = {};
  late final CodeGuard _codes = CodeGuard(
    maxAttempts: maxCodeAttempts,
    lockout: codeLockout,
    now: _clock,
  );

  /// Lugares heredados que aún no ocupó nadie.
  final Set<String> _seats = {};

  /// Lugares guardados de invitados que perdieron el socket, con la espera
  /// ([seatHold]) tras la que salen.
  final Map<String, Timer> _held = {};

  /// Frecu que se tomó en el último [start]; nula en una frecu nueva, donde
  /// el anfitrión es el primero en unirse.
  InheritedRoom? _taken;

  /// `share_audio` vigente de quien comparte el audio de su teléfono, con su
  /// id: solo comparte una persona a la vez. Nulo si nadie comparte.
  SignalingShareAudioMessage? _sharing;

  /// Si el audio compartido de la frecu no tiene límite (quien la abrió
  /// tiene Pro). Se pregunta en cada `share_audio` y al acabarse el tiempo.
  final bool Function() _unlimitedShare;

  /// Audio compartido gratis de cada frecu sin Pro.
  final Duration freeShare;

  /// Audio compartido ya usado en esta frecu, sin contar el tramo en curso.
  Duration _shareUsed = Duration.zero;

  /// Desde cuándo comparte quien comparte ahora, o nulo.
  DateTime? _shareSince;

  /// Corta el audio compartido al acabarse el tiempo gratis.
  Timer? _shareLimit;

  /// Se está deteniendo: no se aceptan conexiones nuevas.
  bool _closing = false;

  /// Se detiene porque pasó la frecu: no avisa `room_closed`.
  bool _handingOver = false;
  final StreamController<SignalingMessage> _messagesController =
      StreamController<SignalingMessage>.broadcast();

  static bool get _isTest =>
      Platform.environment.containsKey('FLUTTER_TEST') ||
      Zone.current[#test.declarer] != null;

  /// Cuánto espera el anfitrión de la app los latidos de un invitado antes
  /// de darlo por caído: más que los 15 s del latido, porque un teléfono con
  /// la pantalla apagada puede quedarse sin red un rato y así vuelve a su
  /// lugar. Un socket cerrado se nota igual al instante.
  static const Duration guestHeartbeatTimeout = Duration(seconds: 60);

  /// Tiempo máximo de inactividad antes de considerar desconectado a un par
  /// ([guestHeartbeatTimeout] en la app).
  Duration get peerTimeout =>
      _configuredPeerTimeout ??
      (_isTest ? NetworkConstants.peerTimeout : guestHeartbeatTimeout);

  /// Cuánto se guarda el lugar de un invitado que perdió el socket, lo que
  /// dura su reconexión; en cero (por defecto en pruebas) sale al instante.
  Duration get seatHold =>
      _configuredSeatHold ??
      (_isTest ? Duration.zero : NetworkConstants.seatHold);

  /// Intervalo de chequeo de timeout en el watchdog.
  Duration get watchdogInterval =>
      _configuredWatchdogInterval ??
      (_isTest ? const Duration(milliseconds: 50) : const Duration(seconds: 1));

  /// Indica si el servidor se encuentra activo y escuchando.
  bool get isRunning => _server != null;

  /// Puerto en el que está escuchando el servidor.
  int get port => _server?.port ?? 0;

  /// Stream de los mensajes de señalización que el servidor procesa: los
  /// `join` y los mensajes de quienes ya se unieron, y los rechazos.
  Stream<SignalingMessage> get messages => _messagesController.stream;

  /// Lista de participantes actualmente registrados en el servidor.
  List<Participant> get participants => _participants.values.toList();

  /// Nota musical de la sala si está configurada.
  RoomNote? get note => _note;

  /// Nombre de la frecu que viaja en el `welcome`.
  String? get roomName => _roomName;

  /// La red de la frecu la crea el teléfono del anfitrión: va en su
  /// participante (`ownsNetwork`) para que todos lo sepan. Se fija antes de
  /// [start].
  bool hostOwnsNetwork = false;

  /// Sucesión de la frecu: se configura antes de [start] y se reparte en
  /// `room_state` al entrar o salir alguien.
  final SuccessionLedger succession = SuccessionLedger();

  /// Se llama cuando otro teléfono pregunta con `host_probe` por esta misma
  /// frecu con un turno que gana: este servidor debe cederle la frecu
  /// ([yieldTo]).
  void Function(HostRival rival)? onRival;

  /// Se llama al cambiar la sucesión de una frecu por internet con los hashes
  /// SHA-256 vigentes de los secretos individuales de cada heredero.
  void Function(List<String> hashes)? onSuccessorHashesChanged;

  /// Se llama justo antes de emitir `host_handover` voluntario para autorizar
  /// en la nube el turno siguiente y el hash del heredero elegido.
  void Function({required int nextTerm, required String nextHash})?
  onAuthorizeHandover;

  /// Frecu que tomará el próximo [start] (que la consume): guarda un lugar
  /// a cada persona heredada, y quien se une con su `host` es el anfitrión.
  /// Se fija antes de [start], como [succession].
  InheritedRoom? inherited;

  /// Huella del certificado TLS con el que escucha, o nula sin TLS.
  String? get tlsPin => _tls?.pin;
  TlsIdentity? _tls;

  /// Inicia el servidor de señalización de una frecu nueva.
  ///
  /// Con [tls] escucha WebSocket sobre TLS (`wss`) con ese certificado, como
  /// siempre en la app; sin él, WebSocket sin cifrar (solo en pruebas).
  ///
  /// Si ya había uno en marcha (una frecu anterior que no se cerró), lo
  /// detiene antes: la frecu nueva nunca hereda el código ni los
  /// participantes de la vieja. Si no puede escuchar, lanza el error.
  Future<void> start({
    required String accessCode,
    String? roomName,
    String host = '0.0.0.0',
    int port = NetworkConstants.signalingPort,
    RoomNote? note,
    TlsIdentity? tls,
  }) async {
    if (isRunning) {
      AppLogger.w('Signaling server was still running: restarting it');
      await stop();
    }

    _closing = false;
    _accessCode = accessCode;
    _roomName = roomName;
    _note = note;
    _participants.clear();
    _clientChannels.clear();
    _peerLastSeen.clear();
    _messageTimestamps.clear();
    _lastQuickMessage.clear();
    _lastSosMessage.clear();
    _sessionTokens.clear();
    _codes.clear();
    succession.clear();
    _peerCounter = 0;
    _seedInherited();

    FutureOr<Response> handler(Request request) {
      final info = request.context['shelf.io.connection_info'];
      final address = info is HttpConnectionInfo
          ? info.remoteAddress.address
          : null;
      // Ningún origen web: la app (dart:io) no manda `Origin` y el invitado
      // web entra por el relé, así que una petición con `Origin` es una
      // página de la red local y recibe 403.
      return guardedWebSocketHandler(
        (channel) => accept(LocalConnection(channel, address)),
        maxMessageBytes: maxMessageBytes,
      )(request);
    }

    try {
      if (tls == null) {
        _server = await shelf_io.serve(handler, host, port);
      } else {
        // `HttpServer.bindSecure` no tiene plazo para el apretón TLS.
        final listener = _listener = await TlsServerSocket.bind(
          host,
          port,
          tls.serverContext(),
          handshakeTimeout: tlsHandshakeTimeout,
        );
        final server = _server = HttpServer.listenOn(listener);
        shelf_io.serveRequests(server, handler);
      }
      _tls = tls;
      _startWatchdog();
      AppLogger.i(
        'Signaling server started on $host:${_server!.port}'
        '${tls == null ? ' without TLS' : ''}',
      );
    } on Object catch (e, stackTrace) {
      AppLogger.e('Failed to start signaling server', e, stackTrace);
      rethrow;
    }
  }

  /// Guarda los lugares de la frecu heredada, si la hay.
  void _seedInherited() {
    final inherited = _taken = this.inherited;
    this.inherited = null;
    _seats.clear();
    if (inherited == null) return;
    final now = DateTime.now();
    _peerCounter = inherited.lastPeerNumber;
    for (final member in inherited.seats) {
      _seats.add(member.id);
      _participants[member.id] = Participant(
        id: member.id,
        displayName: member.displayName,
      );
      _peerLastSeen[member.id] = now;
      succession.seed(member);
    }
    // Los invitados web vuelven a su lugar, pero siguen fuera de la sucesión.
    for (final guest in inherited.webSeats) {
      _seats.add(guest.id);
      _participants[guest.id] = guest;
      _peerLastSeen[guest.id] = now;
    }
  }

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

  /// Atiende una conexión nueva, venga de la red local o del relé de la
  /// nube: hasta su `join` aceptado, todo lo demás se ignora. Si no lo
  /// envía en [joinTimeout], se cierra.
  void accept(SignalingConnection channel) {
    if (!isRunning || _closing || _unjoined.length >= maxUnjoinedConnections) {
      unawaited(channel.close());
      return;
    }
    String? assignedPeerId;
    _unjoined[channel] = Timer(joinTimeout, () {
      if (_unjoined.remove(channel) == null) return;
      AppLogger.w('Closing a connection with no join in $joinTimeout');
      unawaited(channel.close());
    });

    channel.incoming.listen(
      (data) {
        assignedPeerId = _onIncoming(channel, assignedPeerId, data);
      },
      onDone: () => _onChannelEnded(channel, assignedPeerId),
      onError: (Object error) {
        AppLogger.w('Client socket error: $error');
        _onChannelEnded(channel, assignedPeerId);
      },
    );
  }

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

  /// Pasa la frecu a [to] y se detiene sin cerrarla: avisa a todos
  /// `host_handover` con el turno siguiente y la salida del anfitrión. Es
  /// `false` si [to] no está conectado, ya es el anfitrión o entró desde el
  /// navegador.
  Future<bool> handOver(String to) async {
    final heir = _participants[to];
    if (!isRunning || heir == null || heir.isHost || heir.web) return false;
    if (!_clientChannels.containsKey(to)) return false;
    final host = _participants.values.where((p) => p.isHost).firstOrNull;
    final nextTerm = succession.term + 1;
    final nextHash = succession.hashFor(to);
    if (nextHash != null) {
      onAuthorizeHandover?.call(nextTerm: nextTerm, nextHash: nextHash);
    }
    _broadcast(
      SignalingMessage.hostHandover(
        to: to,
        term: nextTerm,
        pin: succession.pinOf(to),
      ),
    );
    if (host != null) _broadcast(SignalingMessage.peerLeft(peerId: host.id));
    await _stopHandingOver();
    return true;
  }

  /// Cede la frecu a [rival], que la lleva con un turno que gana: avisa a
  /// todos `host_handover` con su id, su turno, su IP y su puerto, y se
  /// detiene sin `room_closed`.
  Future<void> yieldTo(HostRival rival) async {
    if (!isRunning) return;
    _broadcast(
      SignalingMessage.hostHandover(
        to: rival.host,
        term: rival.term,
        address: rival.address,
        port: rival.port,
        pin: rival.pin,
      ),
    );
    await _stopHandingOver();
  }

  /// Se detiene sin avisar `room_closed`: la frecu sigue en otro teléfono.
  Future<void> _stopHandingOver() async {
    _handingOver = true;
    try {
      await stop();
    } finally {
      _handingOver = false;
    }
  }

  /// Detiene el servidor y cierra todas las conexiones activas.
  Future<void> stop({String reason = 'host_closed'}) async {
    if (!isRunning) return;

    _closing = true;
    _watchdogTimer?.cancel();
    _watchdogTimer = null;
    _peerLastSeen.clear();
    _messageTimestamps.clear();
    _lastQuickMessage.clear();
    _lastSosMessage.clear();
    _sessionTokens.clear();
    _seats.clear();
    for (final timer in _held.values) {
      timer.cancel();
    }
    _held.clear();
    _note = null;
    _roomName = null;
    _sharing = null;
    _closeShareTime();
    _shareUsed = Duration.zero;

    if (!_handingOver) {
      _broadcast(SignalingMessage.roomClosed(reason: reason));
    }

    for (final timer in _unjoined.values) {
      timer.cancel();
    }
    final channels = [..._clientChannels.values, ..._unjoined.keys];
    _unjoined.clear();
    _clientChannels.clear();
    _participants.clear();
    for (final channel in channels) {
      try {
        await channel.close().timeout(const Duration(seconds: 1));
      } on Object catch (e) {
        AppLogger.w('Could not close client socket: $e');
      }
    }

    await _server?.close(force: true);
    _server = null;
    await _listener?.close();
    _listener = null;
    _tls = null;
    _closing = false;
    AppLogger.i('Signaling server stopped');
  }

  /// Cierra streams y libera recursos.
  Future<void> dispose() async {
    await stop();
    await _messagesController.close();
  }
}
