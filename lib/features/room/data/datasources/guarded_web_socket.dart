import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:frecu/core/logging/app_logger.dart';
import 'package:shelf/shelf.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Atiende la subida a WebSocket del servidor de señalización local con un
/// tope de bytes por mensaje que se aplica al recibir: [WebSocketFrameGuard]
/// lee las cabeceras de cada trama antes de que llegue su contenido y cierra
/// el socket en cuanto un mensaje (sumando sus fragmentos) pasa de
/// [maxMessageBytes], sin juntarlo entero en memoria.
///
/// Como `shelf_web_socket`, pero sin orígenes web: la app (dart:io) no manda
/// `Origin` y el invitado web entra por el relé, así que una petición con
/// `Origin` es una página de la red local y recibe 403. Sin compresión.
Handler guardedWebSocketHandler(
  void Function(WebSocketChannel channel) onConnection, {
  required int maxMessageBytes,
}) {
  return (Request request) {
    if (request.method != 'GET') return _notFound();
    final connection = request.headers['Connection'] ?? '';
    final tokens = connection
        .toLowerCase()
        .split(',')
        .map((token) => token.trim());
    if (!tokens.contains('upgrade')) return _notFound();
    if (request.headers['Upgrade']?.toLowerCase() != 'websocket') {
      return _notFound();
    }
    if (request.headers['Sec-WebSocket-Version'] != '13') {
      return Response(400, body: 'Unsupported WebSocket version');
    }
    if (request.protocolVersion != '1.1') {
      return Response(400, body: 'Unexpected HTTP version');
    }
    final key = request.headers['Sec-WebSocket-Key'];
    if (key == null) return Response(400, body: 'Missing Sec-WebSocket-Key');
    if (request.headers['Origin'] != null) {
      return Response.forbidden('Web origins are not allowed');
    }
    request.hijack((channel) {
      final socket = channel.sink;
      if (socket is! Socket) {
        throw ArgumentError('The hijacked sink must be a dart:io Socket');
      }
      socket.add(
        utf8.encode(
          'HTTP/1.1 101 Switching Protocols\r\n'
          'Upgrade: websocket\r\n'
          'Connection: Upgrade\r\n'
          'Sec-WebSocket-Accept: ${WebSocketChannel.signKey(key)}\r\n'
          '\r\n',
        ),
      );
      final webSocket = WebSocket.fromUpgradedSocket(
        GuardedSocket(socket, maxMessageBytes: maxMessageBytes),
        serverSide: true,
        compression: CompressionOptions.compressionOff,
        maxPayloadLength: maxMessageBytes,
      );
      onConnection(IOWebSocketChannel(webSocket));
    });
  };
}

Response _notFound() =>
    Response.notFound('Only WebSocket connections are supported.');

/// Cuenta los bytes de cada mensaje WebSocket que manda un cliente leyendo
/// solo las cabeceras de sus tramas (RFC 6455 §5.2): un mensaje es una trama
/// de texto o binaria más sus continuaciones hasta la que trae FIN.
///
/// [accept] devuelve `false` (y desde entonces siempre `false`) en cuanto la
/// cabecera de una trama dice que el mensaje pasa de [maxMessageBytes], antes
/// de recibir su contenido; también ante tramas que el servidor nunca acepta:
/// sin máscara, con bits reservados (no hay extensiones) o de control largas
/// o fragmentadas.
class WebSocketFrameGuard {
  /// Crea el contador con el tope de bytes por mensaje.
  WebSocketFrameGuard({required this.maxMessageBytes});

  /// Tope de bytes del contenido de un mensaje, sumando sus fragmentos.
  final int maxMessageBytes;

  static const int _first = 0;
  static const int _second = 1;
  static const int _extended = 2;
  static const int _mask = 3;
  static const int _payload = 4;

  /// Mayor contenido de una trama de control (RFC 6455 §5.5).
  static const int _maxControlPayload = 125;

  int _state = _first;
  bool _fin = false;
  int _opcode = 0;
  int _lengthBytesLeft = 0;
  int _length = 0;
  int _maskLeft = 0;
  int _payloadLeft = 0;
  int _messageBytes = 0;
  bool _violated = false;

  /// Si ya se pasó del tope o llegó una trama inválida.
  bool get violated => _violated;

  /// Lee [chunk], la continuación de lo recibido; `false` si el cliente se
  /// pasó del tope o mandó una trama inválida: hay que cerrar el socket.
  bool accept(List<int> chunk) {
    var i = 0;
    while (!_violated && i < chunk.length) {
      switch (_state) {
        case _first:
          final byte = chunk[i++];
          _fin = byte & 0x80 != 0;
          _opcode = byte & 0x0f;
          if (byte & 0x70 != 0) _violate();
          _state = _second;
        case _second:
          final byte = chunk[i++];
          if (byte & 0x80 == 0) {
            _violate();
            break;
          }
          final length = byte & 0x7f;
          _length = 0;
          if (length == 126 || length == 127) {
            _lengthBytesLeft = length == 126 ? 2 : 8;
            _state = _extended;
          } else {
            _length = length;
            _lengthDone();
          }
        case _extended:
          _length = (_length << 8) | chunk[i++];
          // Se corta antes de leer los 8 bytes: el largo nunca desborda.
          if (_length > maxMessageBytes) {
            _violate();
          } else if (--_lengthBytesLeft == 0) {
            _lengthDone();
          }
        case _mask:
          final skip = _min(_maskLeft, chunk.length - i);
          i += skip;
          _maskLeft -= skip;
          if (_maskLeft == 0) _startPayload();
        case _payload:
          final skip = _min(_payloadLeft, chunk.length - i);
          i += skip;
          _payloadLeft -= skip;
          if (_payloadLeft == 0) _frameDone();
      }
    }
    return !_violated;
  }

  bool get _isControl => _opcode & 0x08 != 0;

  void _lengthDone() {
    if (_isControl) {
      if (_length > _maxControlPayload || !_fin) _violate();
    } else if (_opcode == 0) {
      _messageBytes += _length;
    } else {
      _messageBytes = _length;
    }
    if (_messageBytes > maxMessageBytes) _violate();
    _maskLeft = 4;
    _state = _mask;
  }

  void _startPayload() {
    if (_length == 0) {
      _frameDone();
    } else {
      _payloadLeft = _length;
      _state = _payload;
    }
  }

  void _frameDone() {
    if (!_isControl && _fin) _messageBytes = 0;
    _state = _first;
  }

  void _violate() => _violated = true;

  static int _min(int a, int b) => a < b ? a : b;
}

/// [Socket] que pasa lo recibido por un [WebSocketFrameGuard]: al pasarse
/// del tope deja de entregar bytes, termina su stream y destruye el socket.
/// El resto va tal cual al socket envuelto.
class GuardedSocket extends StreamView<Uint8List> implements Socket {
  /// Envuelve [socket] con el tope [maxMessageBytes] por mensaje.
  factory GuardedSocket(Socket socket, {required int maxMessageBytes}) =>
      GuardedSocket._(
        socket,
        _guard(socket, WebSocketFrameGuard(maxMessageBytes: maxMessageBytes)),
      );

  GuardedSocket._(this._socket, super.stream);

  final Socket _socket;

  static Stream<Uint8List> _guard(Socket socket, WebSocketFrameGuard guard) {
    StreamSubscription<Uint8List>? subscription;
    late final StreamController<Uint8List> controller;
    controller = StreamController<Uint8List>(
      sync: true,
      onListen: () {
        subscription = socket.listen(
          (data) {
            if (controller.isClosed) return;
            if (guard.accept(data)) {
              controller.add(data);
              return;
            }
            AppLogger.w('Closing a socket over the signaling message limit');
            unawaited(subscription?.cancel());
            socket.destroy();
            unawaited(controller.close());
          },
          onError: (Object error, StackTrace stackTrace) {
            if (!controller.isClosed) controller.addError(error, stackTrace);
          },
          onDone: () {
            if (!controller.isClosed) unawaited(controller.close());
          },
        );
      },
      onPause: () => subscription?.pause(),
      onResume: () => subscription?.resume(),
      onCancel: () => subscription?.cancel(),
    );
    return controller.stream;
  }

  @override
  Encoding get encoding => _socket.encoding;

  @override
  set encoding(Encoding value) => _socket.encoding = value;

  @override
  void add(List<int> data) => _socket.add(data);

  @override
  void addError(Object error, [StackTrace? stackTrace]) =>
      _socket.addError(error, stackTrace);

  @override
  Future<void> addStream(Stream<List<int>> stream) => _socket.addStream(stream);

  @override
  Future<void> flush() => _socket.flush();

  @override
  Future<void> close() => _socket.close();

  @override
  Future<void> get done => _socket.done;

  @override
  void destroy() => _socket.destroy();

  @override
  void write(Object? object) => _socket.write(object);

  @override
  void writeAll(Iterable<Object?> objects, [String separator = '']) =>
      _socket.writeAll(objects, separator);

  @override
  void writeln([Object? object = '']) => _socket.writeln(object);

  @override
  void writeCharCode(int charCode) => _socket.writeCharCode(charCode);

  @override
  bool setOption(SocketOption option, bool enabled) =>
      _socket.setOption(option, enabled);

  @override
  Uint8List getRawOption(RawSocketOption option) =>
      _socket.getRawOption(option);

  @override
  void setRawOption(RawSocketOption option) => _socket.setRawOption(option);

  @override
  int get port => _socket.port;

  @override
  int get remotePort => _socket.remotePort;

  @override
  InternetAddress get address => _socket.address;

  @override
  InternetAddress get remoteAddress => _socket.remoteAddress;
}
