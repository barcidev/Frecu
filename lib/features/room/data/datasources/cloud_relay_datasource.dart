import 'dart:async';
import 'dart:convert';
import 'dart:io'
    show HttpException, SocketException, TlsException, WebSocketException;

import 'package:frecu/core/constants/cloud_config.dart';
import 'package:frecu/core/logging/app_logger.dart';
import 'package:frecu/core/network/network_return.dart';
import 'package:frecu/features/room/data/datasources/signaling_server_datasource.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Relé del anfitrión con el punto de encuentro en la nube.
///
/// El anfitrión abre un WebSocket con el Durable Object de su frecu. El
/// relé le avisa de cada invitado con sobres `{t:'open',c,k}`,
/// `{t:'msg',c,d}` y `{t:'close',c}`, y cada invitado llega al servidor de
/// señalización como una [SignalingConnection] más, igual que uno de la red
/// local. Si el socket se cae, cierra a todos sus invitados y vuelve a
/// conectar con espera creciente mientras la frecu siga abierta, salvo si
/// otro anfitrión tomó la sala: entonces deja de conectar y avisa
/// [onOutranked]. Un latido (ping del protocolo WebSocket cada
/// [pingInterval], que la nube contesta sola) nota la conexión medio
/// abierta: si no llega el pong, el socket se cierra y el relé reconecta.
///
/// La nube también le manda el [alias] de la frecu (`{t:'alias',alias}`)
/// para el enlace corto, y el relé le publica el nombre y la nota de la
/// frecu ([roomInfo]) con `{t:'room_info',name,n}` cada vez que conecta.
class CloudRelayDataSource {
  /// Crea el relé; [channelFactory] permite inyectar un canal en pruebas.
  CloudRelayDataSource({
    WebSocketChannel Function(Uri uri)? channelFactory,
    this.connectTimeout = const Duration(seconds: 5),
    this.reconnectBaseDelay = const Duration(seconds: 1),
    this.maxReconnectDelay = const Duration(seconds: 15),
    this.pingInterval = const Duration(seconds: 5),
    NetworkReturnWatcher? networkWatcher,
  }) : _channelFactory = channelFactory != null
           ? ((uri, _) => channelFactory(uri))
           : ((uri, headers) => IOWebSocketChannel.connect(
               uri,
               headers: headers,
               pingInterval: pingInterval,
             )),
       _networkReturn = networkWatcher ?? NetworkReturnWatcher();

  final WebSocketChannel Function(Uri uri, Map<String, dynamic>? headers)
  _channelFactory;

  /// Adelanta la espera de reconexión si el teléfono recupera la red.
  final NetworkReturnWatcher _networkReturn;

  /// Espera máxima para abrir el socket.
  final Duration connectTimeout;

  /// Primera espera antes de reconectar.
  final Duration reconnectBaseDelay;

  /// Espera máxima entre reconexiones.
  final Duration maxReconnectDelay;

  /// Cada cuánto el latido manda un ping; sin pong en ese tiempo, el socket
  /// se da por caído.
  final Duration pingInterval;

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  Uri? _uri;
  Map<String, dynamic>? _headers;
  List<String> _successorHashes = const [];
  void Function(SignalingConnection connection)? _onGuest;
  int _attempt = 0;
  int _generation = 0;
  final Map<String, _RelayConnection> _guests = {};
  final StreamController<bool> _connectionController =
      StreamController<bool>.broadcast();
  final StreamController<String?> _aliasController =
      StreamController<String?>.broadcast();
  String? _alias;

  /// Nombre y nota (semitono 0–23) de la frecu, que el relé publica en la
  /// nube cada vez que conecta; sin ella no publica nada.
  ({String name, int? note}) Function()? roomInfo;

  /// Alias de la frecu que dio la nube (`7KQ2X9`), o nulo si no llegó o el
  /// relé está parado.
  String? get alias => _alias;

  /// Cambios de [alias].
  Stream<String?> get aliasChanges => _aliasController.stream;

  /// Código con que la nube cierra el socket de un anfitrión al que otro, con
  /// el mismo secreto, le tomó la sala.
  static const int replacedCloseCode = 4000;

  /// Código con que el anfitrión cierra el relé al cerrar la frecu a
  /// propósito: la nube la cierra sin gracia ni traspaso.
  static const int closedCloseCode = 4001;

  /// Código HTTP con que la nube rechaza un turno menor que el vigente.
  static const int outrankedStatus = 409;

  /// Otro anfitrión lleva la sala con un turno igual o mayor: la nube
  /// rechazó la reconexión (409) o retiró el socket vigente (4000). El relé
  /// ya no vuelve a conectar.
  void Function()? onOutranked;

  /// Si [error], de abrir el socket, es el rechazo de la nube a un turno
  /// menor que el vigente.
  static bool isOutranked(Object error) {
    final cause = error is WebSocketChannelException ? error.inner : error;
    return cause is WebSocketException &&
        cause.httpStatusCode == outrankedStatus;
  }

  /// Si [error], de abrir el socket, es un fallo de red (sin DNS, sin
  /// conexión, conexión cortada o tiempo agotado) y no un rechazo de la
  /// nube.
  static bool isUnreachable(Object error) {
    final cause = error is WebSocketChannelException ? error.inner : error;
    return cause is SocketException ||
        cause is HttpException ||
        cause is TlsException ||
        cause is TimeoutException;
  }

  /// Si el relé está conectado con la nube.
  bool get isConnected => _channel != null;

  /// Cambios de conexión con la nube.
  Stream<bool> get connectionState => _connectionController.stream;

  /// Abre el relé en [uri] y entrega cada invitado a [onGuest].
  ///
  /// Lanza el error si la primera conexión falla; las siguientes caídas se
  /// reintentan solas hasta [stop].
  Future<void> start(
    Uri uri, {
    required void Function(SignalingConnection connection) onGuest,
    Map<String, dynamic>? headers,
  }) async {
    await stop();
    _uri = uri;
    _headers = headers == null
        ? null
        : Map<String, dynamic>.unmodifiable(headers);
    _onGuest = onGuest;
    _attempt = 0;
    await _connect(++_generation);
  }

  /// Registra en la nube los hashes SHA-256 de los herederos elegibles para
  /// tomar la sala durante el periodo de gracia.
  void publishSuccessors(List<String> hashes) {
    _successorHashes = List<String>.unmodifiable(hashes);
    _send({'t': 'successors', 'hashes': _successorHashes});
  }

  /// Autoriza en la nube un traspaso voluntario inmediato hacia [nextHash]
  /// con el turno [nextTerm].
  void authorizeHandover({required int nextTerm, required String nextHash}) {
    _send({'t': 'handover', 'nextTerm': nextTerm, 'nextHash': nextHash});
  }

  Future<void> _connect(int generation) async {
    final uri = _uri;
    if (uri == null) return;
    final channel = _channelFactory(uri, _headers);
    try {
      await channel.ready.timeout(connectTimeout);
    } on Object {
      unawaited(channel.sink.close());
      rethrow;
    }
    if (generation != _generation) {
      unawaited(channel.sink.close());
      return;
    }
    _channel = channel;
    _attempt = 0;
    _connectionController.add(true);
    AppLogger.i('Cloud relay connected');
    AppLogger.step('relay: connected');
    _subscription = channel.stream.listen(
      _onEnvelope,
      onDone: () => _onDropped(channel, generation),
      onError: (Object error) {
        AppLogger.w('Cloud relay error: $error');
        _onDropped(channel, generation);
      },
    );
    _publishRoomInfo();
    if (_successorHashes.isNotEmpty) {
      _send({'t': 'successors', 'hashes': _successorHashes});
    }
  }

  /// Publica en la nube el nombre y la nota de la frecu, sin nombre vacío ni
  /// nota nula.
  void _publishRoomInfo() {
    final info = roomInfo?.call();
    if (info == null) return;
    final name = info.name.trim();
    _send({
      't': 'room_info',
      if (name.isNotEmpty) 'name': name,
      if (info.note case final note?) 'n': note,
    });
  }

  void _setAlias(String? alias) {
    if (alias == _alias) return;
    _alias = alias;
    if (!_aliasController.isClosed) _aliasController.add(alias);
  }

  /// El sobre JSON de [data], o nulo si no es un objeto JSON.
  static Map<String, dynamic>? _decode(dynamic data) {
    if (data is! String) return null;
    try {
      return jsonDecode(data) as Map<String, dynamic>;
    } on Object {
      return null;
    }
  }

  /// El alias de la frecu que mandó la nube; se ignora si no tiene la forma.
  void _onAlias(Object? alias) {
    if (alias is String && CloudConfig.isAlias(alias)) _setAlias(alias);
  }

  void _onEnvelope(dynamic data) {
    final envelope = _decode(data);
    if (envelope == null) return;
    if (envelope['t'] == 'alias') return _onAlias(envelope['alias']);
    final id = envelope['c'];
    if (id is! String) return;
    switch (envelope['t']) {
      case 'open':
        final key = envelope['k'];
        final isWeb = envelope['w'] == true;
        final guest = _RelayConnection(
          this,
          id,
          key is String ? key : null,
          web: isWeb,
        );
        _guests[id]?._end();
        _guests[id] = guest;
        _onGuest?.call(guest);
      case 'msg':
        final payload = envelope['d'];
        if (payload is String) _guests[id]?._receive(payload);
      case 'close':
        _guests.remove(id)?._end();
    }
  }

  void _onDropped(WebSocketChannel channel, int generation) {
    if (!identical(_channel, channel)) return;
    AppLogger.step('relay: dropped code=${channel.closeCode}');
    _channel = null;
    unawaited(_subscription?.cancel());
    _subscription = null;
    _endGuests();
    _connectionController.add(false);
    if (generation != _generation || _uri == null) return;
    if (channel.closeCode == replacedCloseCode) return _outranked(generation);
    AppLogger.w('Cloud relay dropped: reconnecting');
    _scheduleReconnect(generation);
  }

  void _scheduleReconnect(int generation) {
    final factor = 1 << _attempt.clamp(0, 4);
    final delay = reconnectBaseDelay * factor;
    _attempt++;
    unawaited(
      _reconnectAfter(
        delay > maxReconnectDelay ? maxReconnectDelay : delay,
        generation,
      ),
    );
  }

  /// Espera [delay], o menos si vuelve la red, y vuelve a conectar.
  Future<void> _reconnectAfter(Duration delay, int generation) async {
    await _networkReturn.wait(
      delay,
      cancelled: () => generation != _generation,
    );
    if (generation != _generation) return;
    try {
      await _connect(generation);
    } on Object catch (e) {
      AppLogger.w('Cloud relay reconnect failed: $e');
      if (generation != _generation) return;
      if (isOutranked(e)) return _outranked(generation);
      _scheduleReconnect(generation);
    }
  }

  /// Otro anfitrión tomó la sala: no vuelve a conectar y avisa una vez.
  void _outranked(int generation) {
    if (generation != _generation) return;
    AppLogger.i('Cloud relay outranked: another host leads the room');
    _generation++;
    _uri = null;
    onOutranked?.call();
  }

  void _send(Map<String, Object> envelope) {
    final channel = _channel;
    if (channel == null) return;
    try {
      channel.sink.add(jsonEncode(envelope));
    } on Object catch (e) {
      AppLogger.w('Could not send through cloud relay: $e');
    }
  }

  void _endGuests() {
    final guests = List<_RelayConnection>.from(_guests.values);
    _guests.clear();
    for (final guest in guests) {
      guest._end();
    }
  }

  /// Código con que [stop] cierra el socket; [closeRoom] lo fija una vez.
  int? _closeCode;

  /// El anfitrión cerró la frecu: detiene el relé cerrando el socket con
  /// [closedCloseCode] para que la nube la cierre sin gracia ni traspaso.
  Future<void> closeRoom() async {
    _closeCode = closedCloseCode;
    try {
      await stop();
    } finally {
      _closeCode = null;
    }
  }

  /// Cierra el relé y a todos sus invitados; no vuelve a conectar.
  Future<void> stop() async {
    final closeCode = _closeCode;
    _generation++;
    _uri = null;
    _headers = null;
    _successorHashes = const [];
    _onGuest = null;
    _setAlias(null);
    _endGuests();
    final channel = _channel;
    _channel = null;
    await _subscription?.cancel();
    _subscription = null;
    if (channel != null) {
      _connectionController.add(false);
      try {
        final close = closeCode == null
            ? channel.sink.close()
            : channel.sink.close(closeCode, 'Frecu cerrada');
        await close.timeout(const Duration(seconds: 1));
      } on Object catch (e) {
        AppLogger.w('Could not close cloud relay: $e');
      }
    }
  }

  /// Cierra el relé y libera sus streams.
  Future<void> dispose() async {
    await stop();
    await _connectionController.close();
    await _aliasController.close();
  }
}

/// Un invitado que llega por el relé de la nube.
class _RelayConnection implements SignalingConnection {
  _RelayConnection(this._relay, this._id, this.remoteKey, {this.web = false});

  final CloudRelayDataSource _relay;
  final String _id;
  final StreamController<Object?> _incoming = StreamController<Object?>();

  @override
  final String? remoteKey;

  @override
  bool get remote => true;

  @override
  final bool web;

  @override
  Stream<Object?> get incoming => _incoming.stream;

  @override
  void send(String data) {
    if (_incoming.isClosed) return;
    _relay._send({'t': 'msg', 'c': _id, 'd': data});
  }

  @override
  void admit() {
    if (_incoming.isClosed) return;
    _relay._send({'t': 'admit', 'c': _id});
  }

  @override
  Future<void> close() async {
    if (_incoming.isClosed) return;
    _relay._send({'t': 'close', 'c': _id});
    if (identical(_relay._guests[_id], this)) _relay._guests.remove(_id);
    _end();
  }

  void _receive(String data) {
    if (!_incoming.isClosed) _incoming.add(data);
  }

  void _end() {
    if (!_incoming.isClosed) unawaited(_incoming.close());
  }
}
