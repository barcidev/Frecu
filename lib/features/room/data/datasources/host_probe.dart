import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:frecu/core/logging/app_logger.dart';
import 'package:frecu/core/network/tls_identity.dart';
import 'package:frecu/features/room/data/models/signaling_message.dart';
import 'package:frecu/features/room/domain/entities/room_reach.dart';
import 'package:frecu/features/room/domain/entities/room_succession.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Si el anfitrión con el turno [term] y el id [host] gana al que lleva el
/// turno [otherTerm] con el id [otherHost]: gana el turno mayor y, a igual
/// turno, el `peer_N` menor (quien llegó antes a la frecu).
bool outranks({
  required int term,
  required String host,
  required int otherTerm,
  required String otherHost,
}) {
  if (term != otherTerm) return term > otherTerm;
  final rank = _rank(host).compareTo(_rank(otherHost));
  return rank == 0 ? host.compareTo(otherHost) < 0 : rank < 0;
}

/// Número de un id `peer_N`; los que no lo tienen van al final.
int _rank(String id) =>
    int.tryParse(id.replaceFirst('peer_', '')) ?? 0x7fffffff;

/// Otro teléfono que lleva la misma frecu con un turno que gana: [host] con
/// el turno [term], en [address] y [port], con el certificado TLS de huella
/// [pin].
class HostRival {
  /// Crea el rival.
  const HostRival({
    required this.host,
    required this.term,
    required this.address,
    required this.port,
    this.pin,
  });

  /// Huella del certificado TLS de su servidor (la de su miembro en la
  /// sucesión); nula por internet.
  final String? pin;

  /// Id de quien la lleva.
  final String host;

  /// Su turno.
  final int term;

  /// IPv4 de su servidor.
  final String address;

  /// Puerto de su servidor.
  final int port;

  /// Si [port] está dentro del rango TCP válido (`1..65535`).
  static bool isValidPort(int port) => port >= 1 && port <= 65535;

  /// Quien pregunta con [probe] desde [address], si su turno gana al de
  /// este servidor ([term] de [host]), su puerto es válido y no salta más de
  /// un turno (`probe.term <= term + 1`); si no, nulo.
  static HostRival? challenging(
    SignalingHostProbeMessage probe, {
    required String address,
    required int term,
    required String host,
    String? pin,
  }) {
    if (!isValidPort(probe.port) || probe.term > term + 1) return null;
    final wins = outranks(
      term: probe.term,
      host: probe.host,
      otherTerm: term,
      otherHost: host,
    );
    if (!wins) return null;
    return HostRival(
      host: probe.host,
      term: probe.term,
      address: address,
      port: probe.port,
      pin: pin,
    );
  }
}

/// Pregunta con `host_probe`, mientras este teléfono lleva una frecu local
/// con traspaso, en las IPs de quienes salieron de su sucesión: si alguno
/// lleva la misma frecu con un turno que gana, lo avisa una vez.
///
/// Una IP que no responde se pregunta cada vez menos (cada [interval], luego
/// el doble, hasta [maxBackoff]) y se olvida tras [forgetAfter] sin
/// responder, para no gastar batería abriendo sockets sin fin hacia un
/// teléfono que se fue.
class HostProbe {
  /// Crea la pregunta; [port] fija el puerto al que preguntar (en pruebas),
  /// y sin él se pregunta en el de la frecu. `connect` abre el socket y [clock]
  /// da la hora (en pruebas).
  HostProbe({
    this.port,
    this.interval = const Duration(seconds: 3),
    this.timeout = const Duration(seconds: 1),
    this.maxBackoff = defaultMaxBackoff,
    this.forgetAfter = defaultForgetAfter,
    this._connect,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  /// Espera máxima entre dos preguntas a una IP que no responde: el
  /// retroceso pasa por 3, 6, 12, 24 y 48 s y se queda en 60 s.
  static const Duration defaultMaxBackoff = Duration(seconds: 60);

  /// Tiempo sin respuesta tras el que se olvida una IP: con el retroceso son
  /// unas 7 preguntas en ~2,5 min, en vez de una cada 3 s toda la frecu. Si
  /// esa persona vuelve a la frecu, su IP se recuerda de nuevo.
  static const Duration defaultForgetAfter = Duration(minutes: 2);

  /// Puerto al que preguntar; nulo: el del servidor de la frecu.
  final int? port;

  /// Cada cuánto se pregunta.
  final Duration interval;

  /// Espera máxima de cada pregunta (y de la conexión de su socket).
  final Duration timeout;

  /// Espera máxima entre dos preguntas a una IP que no responde.
  final Duration maxBackoff;

  /// Tiempo sin respuesta tras el que se deja de preguntar a una IP.
  final Duration forgetAfter;

  /// Abre el socket (en pruebas); nulo: [IOWebSocketChannel] con [timeout].
  final WebSocketChannel Function(Uri uri)? _connect;

  final DateTime Function() _clock;

  /// Retroceso de cada IP que no respondió a su última pregunta.
  final Map<String, _Backoff> _backoff = {};

  /// IPv4 de cada persona que se vio en la sucesión en esta sesión.
  final Map<String, String> _seen = {};

  /// Huellas de los certificados TLS que anunciaron quienes estuvieron en
  /// cada IPv4: solo se pregunta a un servidor con una de ellas (el
  /// `host_probe` lleva el código).
  final Map<String, Set<String>> _pins = {};

  /// IPs que rechazaron el código: llevan otra frecu.
  final Set<String> _refused = {};

  Timer? _timer;
  int _generation = 0;
  bool _busy = false;

  /// Está preguntando.
  bool get running => _timer != null;

  /// Recuerda las IPs de [state]; con `null` (sin frecu), las olvida.
  void remember(RoomSuccession? state) {
    if (state == null) {
      _seen.clear();
      _pins.clear();
      _refused.clear();
      _backoff.clear();
      return;
    }
    for (final member in state.members) {
      final address = member.address;
      if (address == null) continue;
      _seen[member.id] = address;
      if (member.pin case final pin?) (_pins[address] ??= {}).add(pin);
      // Volvió a la frecu: si sale otra vez, se pregunta desde cero.
      _backoff.remove(address);
    }
  }

  /// IPs de quienes salieron de [state]: sin las de quienes siguen (este
  /// teléfono incluido) ni las que rechazaron el código.
  List<String> absent(RoomSuccession state) {
    final present = {for (final member in state.members) ?member.address};
    return {
      for (final MapEntry(key: id, value: address) in _seen.entries)
        if (!state.order.contains(id) &&
            !present.contains(address) &&
            !_refused.contains(address))
          address,
    }.toList();
  }

  /// Pregunta cada [interval] con la sucesión de [state] como [me], que
  /// lleva la frecu en [serverPort]; al primer rival que gana, se detiene y
  /// llama a [onRival].
  void start({
    required RoomSuccession? Function() state,
    required String me,
    required int serverPort,
    required void Function(HostRival rival) onRival,
  }) {
    stop();
    final generation = _generation;
    _timer = Timer.periodic(
      interval,
      (_) => unawaited(_tick(generation, state(), me, serverPort, onRival)),
    );
  }

  /// Deja de preguntar.
  void stop() {
    _generation++;
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _tick(
    int generation,
    RoomSuccession? state,
    String me,
    int serverPort,
    void Function(HostRival rival) onRival,
  ) async {
    if (_busy || state == null) return;
    if (!state.handover || state.reach != RoomReach.local) return;
    _busy = true;
    try {
      for (final address in absent(state)) {
        final now = _clock();
        if (!_due(address, now)) continue;
        final answer = await _probe(
          address,
          port ?? serverPort,
          accessCode: state.accessCode,
          term: state.term,
          host: me,
          serverPort: serverPort,
          pins: _pins[address] ?? const {},
        );
        if (generation != _generation) return;
        if (answer == null) {
          _unanswered(address, now);
          continue;
        }
        _backoff.remove(address);
        final rival = _judge(
          answer.reply,
          address,
          term: state.term,
          host: me,
          pin: answer.pin,
        );
        if (rival == null) continue;
        stop();
        onRival(rival);
        return;
      }
    } finally {
      _busy = false;
    }
  }

  /// Si toca preguntar a [address] en [now]. Se adelanta medio [interval]
  /// para que el retraso del temporizador no salte una vuelta.
  bool _due(String address, DateTime now) {
    final backoff = _backoff[address];
    if (backoff == null) return true;
    return !now.isBefore(backoff.next.subtract(interval ~/ 2));
  }

  /// [address] no respondió a la pregunta que empezó en [now]: dobla su
  /// espera hasta [maxBackoff] y, tras [forgetAfter] sin respuesta, la
  /// olvida.
  void _unanswered(String address, DateTime now) {
    final previous = _backoff[address];
    final since = previous?.since ?? now;
    if (now.difference(since) >= forgetAfter) {
      _backoff.remove(address);
      _seen.removeWhere((_, seen) => seen == address);
      AppLogger.d('Host probe gave up on $address');
      return;
    }
    final doubled = previous == null ? interval : previous.delay * 2;
    final delay = doubled > maxBackoff ? maxBackoff : doubled;
    _backoff[address] = _Backoff(
      since: since,
      delay: delay,
      next: now.add(delay),
    );
  }

  /// Pregunta en [address] y [port], al servidor con el certificado de
  /// huella [pin], con el turno [term] de [host], que lleva la frecu de
  /// [accessCode] en [serverPort]. Devuelve el rival si su respuesta gana;
  /// nulo si no gana, si no responde o si rechaza el código (y entonces esa
  /// IP no se vuelve a preguntar).
  Future<HostRival?> ask(
    String address,
    int port, {
    required String accessCode,
    required int term,
    required String host,
    required int serverPort,
    required String? pin,
  }) async {
    final answer = await _probe(
      address,
      port,
      accessCode: accessCode,
      term: term,
      host: host,
      serverPort: serverPort,
      pins: {?pin},
    );
    return answer == null
        ? null
        : _judge(
            answer.reply,
            address,
            term: term,
            host: host,
            pin: answer.pin ?? pin,
          );
  }

  /// Envía el `host_probe` a [address] y [port] por TLS, solo a un servidor
  /// con un certificado de huella en [pins]; devuelve su respuesta y la
  /// huella que vio, o nula si no responde, si el puerto no es válido o sin
  /// huellas (el `host_probe` lleva el código: nunca va a un servidor sin
  /// fijar).
  Future<_Answer?> _probe(
    String address,
    int port, {
    required String accessCode,
    required int term,
    required String host,
    required int serverPort,
    required Set<String> pins,
  }) async {
    if (!HostRival.isValidPort(port)) return null;
    if (pins.isEmpty && _connect == null) return null;
    return _exchange(
      Uri(scheme: 'wss', host: address, port: port),
      pins,
      SignalingMessage.hostProbe(
        accessCode: accessCode,
        term: term,
        host: host,
        port: serverPort,
      ),
    );
  }

  /// El rival que [reply] de [address] trae si gana al turno [term] de
  /// [host]; si rechaza el código, esa IP no se vuelve a preguntar.
  HostRival? _judge(
    SignalingMessage reply,
    String address, {
    required int term,
    required String host,
    String? pin,
  }) {
    return switch (reply) {
      SignalingRejectedMessage() => _refuse(address),
      SignalingHostProbeMessage() => HostRival.challenging(
        reply,
        address: address,
        term: term,
        host: host,
        pin: pin,
      ),
      // Una respuesta que no es de `host_probe`: nadie disputa la frecu.
      // Cada mensaje va nombrado para que el compilador avise si llega uno
      // nuevo.
      SignalingJoinMessage() => null,
      SignalingWelcomeMessage() => null,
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
  }

  /// [address] rechazó el código: no se le vuelve a preguntar.
  HostRival? _refuse(String address) {
    _refused.add(address);
    return null;
  }

  /// Envía [probe] a [uri] y devuelve su respuesta (`host_probe` o
  /// `rejected`) y la huella del certificado que vio; nula si no responde a
  /// tiempo.
  Future<_Answer?> _exchange(
    Uri uri,
    Set<String> pins,
    SignalingMessage probe,
  ) async {
    WebSocketChannel? channel;
    HttpClient? client;
    String? seen;
    try {
      final connect = _connect;
      if (connect != null) {
        channel = connect(uri);
      } else {
        // `connectionTimeout` corta el intento TCP de fondo (no solo la
        // espera) y cerrar el cliente al final aborta el que siga abierto.
        client = TlsPin.client(
          anyOf: pins,
          onSeen: (pin) => seen = pin,
          connectionTimeout: timeout,
        );
        channel = IOWebSocketChannel.connect(
          uri,
          connectTimeout: timeout,
          customClient: client,
        );
      }
      await channel.ready.timeout(timeout);
      channel.sink.add(jsonEncode(probe.toJson()));
      final reply = await channel.stream
          .map(SignalingMessage.tryDecode)
          .firstWhere(
            (m) =>
                m is SignalingHostProbeMessage || m is SignalingRejectedMessage,
          )
          .timeout(timeout);
      return (reply: reply!, pin: seen);
    } on Object catch (e) {
      AppLogger.d('No host answered at $uri: $e');
      return null;
    } finally {
      unawaited(_close(channel));
      client?.close(force: true);
    }
  }

  static Future<void> _close(WebSocketChannel? channel) async {
    try {
      await channel?.sink.close();
    } on Object {
      // Ya estaba cerrado.
    }
  }
}

/// Respuesta a un `host_probe` y la huella del certificado de quien la dio
/// (nula si la conexión no fue por TLS, en pruebas).
typedef _Answer = ({SignalingMessage reply, String? pin});

/// Retroceso de una IP que no responde: sin respuesta desde [since], la
/// próxima pregunta va en [next], tras esperar [delay].
class _Backoff {
  const _Backoff({
    required this.since,
    required this.delay,
    required this.next,
  });

  final DateTime since;
  final Duration delay;
  final DateTime next;
}
