import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:frecu/core/constants/network_constants.dart';
import 'package:frecu/core/logging/app_logger.dart';
import 'package:frecu/core/network/tls_identity.dart';
import 'package:frecu/features/room/data/models/signaling_message.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Cliente WebSocket para conectarse al servidor de señalización de una sala.
class SignalingClientDataSource {
  /// Constructor con intervalos de heartbeat y límite de conexión
  /// configurables; [channelFactory] abre el canal (para pruebas).
  SignalingClientDataSource({
    this.heartbeatInterval = NetworkConstants.heartbeatInterval,
    this.peerTimeout = NetworkConstants.peerTimeout,
    this.connectTimeout = defaultConnectTimeout,
    this.cloudPingInterval = defaultCloudPingInterval,
    this.hostSilenceTimeout = defaultHostSilenceTimeout,
    this.watchdogInterval = const Duration(seconds: 1),
    this.channelFactory,
  });

  /// Latido corto del invitado por internet: el Durable Object lo responde
  /// solo con [beatAck], sin despertarse ni pasarlo al anfitrión. Cadenas
  /// exactas, como en `cloud/src/room.ts`.
  static const String beatSignal = '{"type":"beat"}';

  /// Respuesta del Durable Object a [beatSignal].
  static const String beatAck = '{"type":"beat_ack"}';

  /// Con `beat_ack`, cada cuánto va el `ping` de aplicación al anfitrión:
  /// el anfitrión de la app suelta a un invitado tras 60 s sin mensajes.
  static const Duration defaultCloudPingInterval = Duration(seconds: 30);

  /// Con `beat_ack`, sin ningún mensaje del anfitrión en este tiempo (el
  /// `pong` de su `ping` cada 30 s) el socket también se da por caído.
  static const Duration defaultHostSilenceTimeout = Duration(seconds: 45);

  /// Límite por defecto para abrir el WebSocket: sin él, una IP sin
  /// anfitrión deja la conexión colgada hasta el límite del sistema (75 s o
  /// más).
  static const Duration defaultConnectTimeout = Duration(seconds: 5);

  /// Intervalo entre envíos periódicos de ping.
  final Duration heartbeatInterval;

  /// Tiempo máximo sin actividad antes de desconectar.
  final Duration peerTimeout;

  /// Tiempo máximo para que el WebSocket quede abierto.
  final Duration connectTimeout;

  /// Intervalo del `ping` por internet una vez que llega `beat_ack`.
  final Duration cloudPingInterval;

  /// Silencio máximo del anfitrión por internet una vez que llega
  /// `beat_ack`.
  final Duration hostSilenceTimeout;

  /// Cada cuánto se miran los plazos.
  final Duration watchdogInterval;

  /// Abre el canal en pruebas; nulo, la conexión real (por TLS en local).
  final WebSocketChannel Function(Uri uri)? channelFactory;

  WebSocketChannel? _channel;

  /// Huella del certificado del servidor local (`wss`) de la última
  /// conexión abierta, o nula (por internet o sin TLS).
  String? _serverPin;

  /// Huella del certificado TLS del servidor local al que conectó: la de la
  /// invitación o, sin ella, la que vio al conectar (TOFU), para exigirla al
  /// reconectar. Nula por internet o sin TLS.
  String? get serverPin => _serverPin;
  StreamSubscription<dynamic>? _subscription;
  Timer? _heartbeatTimer;
  Timer? _watchdogTimer;
  DateTime? _lastReceivedTime;

  /// Socket de invitado del Worker (`/rooms/<id>/guest`): usa `beat`.
  bool _viaCloud = false;
  bool _beatSent = false;
  bool _beatAcked = false;
  DateTime? _lastFromHostTime;
  DateTime? _lastPingTime;

  /// Sube con cada `connect`: un intento que abre cuando ya hay otro más
  /// nuevo se descarta en lugar de pisar al canal nuevo.
  int _connectGeneration = 0;

  final StreamController<SignalingMessage> _messagesController =
      StreamController<SignalingMessage>.broadcast();

  final StreamController<bool> _connectionStateController =
      StreamController<bool>.broadcast();

  /// Indica si el cliente está conectado activamente al servidor: solo
  /// después de que el WebSocket quedó abierto.
  bool get isConnected => _channel != null;

  /// Cuándo llegó el último mensaje o `pong` del anfitrión (el latido), o
  /// nulo sin conexión.
  DateTime? get lastReceivedAt => _lastReceivedTime;

  /// Stream reactivo de mensajes recibidos desde el servidor.
  Stream<SignalingMessage> get messages => _messagesController.stream;

  /// Stream reactivo del estado de conexión (true: conectado, false:
  /// desconectado). Un intento que no llega a abrir no emite nada.
  Stream<bool> get connectionState => _connectionStateController.stream;

  /// Conecta con el servidor de señalización en la URI indicada.
  ///
  /// Un servidor local va por `wss` con su certificado autofirmado: con
  /// [pin] solo se acepta el certificado de esa huella; sin ella, el primero
  /// que se vea (TOFU), cuya huella queda en [serverPin]. Por internet
  /// (`wss` al punto de encuentro) vale la confianza del sistema.
  ///
  /// Espera como mucho [connectTimeout] a que el WebSocket abra; si no abre
  /// lanza la excepción del intento (`TimeoutException`,
  /// `WebSocketChannelException`, `SocketException`, `HandshakeException`
  /// si el certificado no es el de la huella…) y el cliente queda
  /// desconectado sin haber emitido nada.
  Future<void> connect(Uri uri, {String? pin}) async {
    final generation = ++_connectGeneration;
    await _close();

    WebSocketChannel? pending;
    HttpClient? client;
    String? seen;
    try {
      final factory = channelFactory;
      if (factory != null) {
        pending = factory(uri);
      } else if (isLocalTlsUri(uri)) {
        client = TlsPin.client(
          pin: pin,
          onSeen: (value) => seen = value,
          connectionTimeout: connectTimeout,
        );
        pending = IOWebSocketChannel.connect(uri, customClient: client);
      } else {
        pending = WebSocketChannel.connect(uri);
      }
      await pending.ready.timeout(connectTimeout);
    } on Object catch (e) {
      AppLogger.w('Failed to connect to signaling server at $uri: $e');
      // Si abre tarde, que no quede un socket huérfano.
      pending?.sink.close().ignore();
      client?.close(force: true);
      rethrow;
    }
    // El socket ya se soltó del cliente HTTP: cerrarlo no lo corta.
    client?.close();

    final channel = pending;
    if (generation != _connectGeneration) {
      channel.sink.close().ignore();
      throw StateError('Connection to $uri superseded by a newer one');
    }
    _channel = channel;
    _serverPin = isLocalTlsUri(uri) ? (seen ?? pin) : null;
    _lastReceivedTime = DateTime.now();
    _lastFromHostTime = _lastReceivedTime;
    _lastPingTime = _lastReceivedTime;
    _viaCloud = isCloudGuestUri(uri);
    _beatSent = false;
    _beatAcked = false;
    _startHeartbeatTimers();
    _connectionStateController.add(true);
    AppLogger.i('Connected to signaling server at $uri');

    _subscription = channel.stream.listen(
      _onDataReceived,
      onDone: () {
        AppLogger.i('Signaling client stream closed');
        _handleDisconnected(channel);
      },
      onError: (Object error) {
        AppLogger.w('Signaling client error: $error');
        _handleDisconnected(channel);
      },
    );
  }

  void _startHeartbeatTimers() {
    _heartbeatTimer?.cancel();
    _watchdogTimer?.cancel();

    _heartbeatTimer = Timer.periodic(heartbeatInterval, (_) => _beat());

    _watchdogTimer = Timer.periodic(watchdogInterval, (_) {
      _checkWatchdogTimeout();
    });
  }

  /// Con `beat_ack`, `beat` en cada latido y `ping` cada
  /// [cloudPingInterval]; sin él (red local o un Worker anterior), `ping` en
  /// cada latido como siempre.
  void _beat() {
    if (!isConnected) return;
    final now = DateTime.now();
    if (_beatAcked) {
      _sendRaw(beatSignal);
      final last = _lastPingTime;
      if (last != null && now.difference(last) < cloudPingInterval) return;
    }
    _lastPingTime = now;
    send(SignalingMessage.ping(timestamp: now.millisecondsSinceEpoch));
  }

  void _checkWatchdogTimeout() {
    final channel = _channel;
    if (channel == null || _lastReceivedTime == null) return;
    final now = DateTime.now();
    final elapsed = now.difference(_lastReceivedTime!);
    final fromHost = now.difference(_lastFromHostTime ?? now);
    if (elapsed > peerTimeout) {
      AppLogger.w(
        'Signaling client heartbeat watchdog timeout: '
        '$elapsed > $peerTimeout',
      );
    } else if (_beatAcked && fromHost > hostSilenceTimeout) {
      AppLogger.w(
        'Signaling client host silence timeout: '
        '$fromHost > $hostSilenceTimeout',
      );
    } else {
      return;
    }
    channel.sink.close().ignore();
    _handleDisconnected(channel);
  }

  /// Si [uri] es el servidor local de un anfitrión sobre TLS (`wss` que no
  /// es el socket de invitado del punto de encuentro).
  static bool isLocalTlsUri(Uri uri) =>
      uri.scheme == 'wss' && !isCloudGuestUri(uri);

  /// Si [uri] es el socket de invitado del Worker (`…/rooms/<id>/guest`).
  static bool isCloudGuestUri(Uri uri) {
    final segments = uri.pathSegments;
    return segments.length >= 3 &&
        segments.last == 'guest' &&
        segments[segments.length - 3] == 'rooms';
  }

  void _onDataReceived(dynamic data) {
    _lastReceivedTime = DateTime.now();
    if (data == beatAck) {
      _beatAcked = true;
      return;
    }
    _lastFromHostTime = _lastReceivedTime;
    // Ya con respuesta del anfitrión, prueba una vez el latido corto: si el
    // Worker responde `beat_ack`, se usa.
    if (_viaCloud && !_beatSent) {
      _beatSent = true;
      _sendRaw(beatSignal);
    }
    try {
      final jsonMap = jsonDecode(data as String) as Map<String, dynamic>;
      if (jsonMap['t'] == hostLostSignal) {
        AppLogger.step('client: host lost');
        _dropOnHostLost();
        return;
      }
      final message = SignalingMessage.fromJson(jsonMap);
      if (!_messagesController.isClosed) _messagesController.add(message);
    } on Object catch (e, stackTrace) {
      AppLogger.e('Failed to parse signaling message: $data', e, stackTrace);
    }
  }

  /// Aviso del punto de encuentro (`{"t":"host_lost"}`, fuera del
  /// protocolo): el anfitrión de una frecu por internet se cayó y la nube
  /// espera a su sucesor.
  static const String hostLostSignal = 'host_lost';

  /// El anfitrión por internet se cayó: el socket se suelta como en una
  /// caída, para que la reconexión (o el plan de caída) empiece ya.
  void _dropOnHostLost() {
    final channel = _channel;
    if (channel == null) return;
    AppLogger.w('Internet host lost: dropping the guest socket');
    channel.sink.close().ignore();
    _handleDisconnected(channel);
  }

  /// Envía un mensaje de señalización al servidor.
  void send(SignalingMessage message) {
    final channel = _channel;
    if (channel == null) {
      AppLogger.w('Cannot send message: client is not connected');
      return;
    }

    try {
      final payload = jsonEncode(message.toJson());
      channel.sink.add(payload);
    } on Object catch (e, stackTrace) {
      AppLogger.e('Failed to send signaling message', e, stackTrace);
    }
  }

  void _sendRaw(String payload) {
    final channel = _channel;
    if (channel == null) return;
    try {
      channel.sink.add(payload);
    } on Object catch (e, stackTrace) {
      AppLogger.e('Failed to send signaling beat', e, stackTrace);
    }
  }

  /// Suelta [channel] si sigue siendo el canal activo y avisa una sola vez
  /// de la desconexión; un canal viejo ya reemplazado no hace nada.
  void _handleDisconnected(WebSocketChannel channel) {
    if (!identical(_channel, channel)) return;
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    _watchdogTimer?.cancel();
    _watchdogTimer = null;
    _lastReceivedTime = null;

    _channel = null;
    unawaited(_subscription?.cancel());
    _subscription = null;
    if (!_connectionStateController.isClosed) {
      _connectionStateController.add(false);
    }
  }

  /// Desconecta el cliente del servidor y descarta cualquier `connect` en
  /// curso.
  Future<void> disconnect() async {
    _connectGeneration++;
    await _close();
  }

  Future<void> _close() async {
    final channel = _channel;
    if (channel == null) return;
    _handleDisconnected(channel);
    try {
      await channel.sink.close().timeout(const Duration(seconds: 2));
    } on Object catch (e) {
      AppLogger.w('Signaling client close failed: $e');
    }
    AppLogger.i('Disconnected from signaling server');
  }

  /// Libera recursos y cierra los controladores de stream.
  Future<void> dispose() async {
    await disconnect();
    await _messagesController.close();
    await _connectionStateController.close();
  }
}
