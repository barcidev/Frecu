import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:frecu/core/logging/app_logger.dart';

/// Servidor TCP con TLS para [HttpServer.listenOn] que no deja colgado un
/// apretón TLS: quien abre TCP y no completa el apretón en
/// [handshakeTimeout] se cierra, y como mucho hay [maxPendingHandshakes] a
/// la vez (las demás conexiones se cierran al llegar).
///
/// `HttpServer.bindSecure` no tiene plazo para el apretón: una conexión que
/// nunca lo termina queda abierta para siempre, por debajo del
/// `idleTimeout` del servidor HTTP. Aquí el apretón va sobre un [RawSocket]
/// propio, que se puede cerrar a mitad.
class TlsServerSocket extends Stream<Socket> implements ServerSocket {
  TlsServerSocket._(
    this._server,
    this._context, {
    required this.handshakeTimeout,
    required this.maxPendingHandshakes,
  }) {
    _controller = StreamController<Socket>(
      onListen: () {
        _subscription = _server.listen(
          _accept,
          onError: _controller.addError,
          onDone: () => unawaited(close()),
        );
      },
      onPause: () => _subscription?.pause(),
      onResume: () => _subscription?.resume(),
      onCancel: close,
    );
  }

  /// Escucha en [address] y [port] con el certificado de [context].
  static Future<TlsServerSocket> bind(
    Object address,
    int port,
    SecurityContext context, {
    Duration handshakeTimeout = const Duration(seconds: 10),
    int maxPendingHandshakes = 16,
  }) async => TlsServerSocket._(
    await RawServerSocket.bind(address, port),
    context,
    handshakeTimeout: handshakeTimeout,
    maxPendingHandshakes: maxPendingHandshakes,
  );

  final RawServerSocket _server;
  final SecurityContext _context;

  /// Plazo para completar el apretón TLS.
  final Duration handshakeTimeout;

  /// Apretones TLS en curso que se admiten a la vez.
  final int maxPendingHandshakes;

  late final StreamController<Socket> _controller;
  StreamSubscription<RawSocket>? _subscription;
  int _pending = 0;
  bool _closed = false;

  void _accept(RawSocket raw) {
    if (_closed || _pending >= maxPendingHandshakes) {
      raw.close();
      return;
    }
    _pending++;
    unawaited(
      RawSecureSocket.secureServer(raw, _context)
          .timeout(handshakeTimeout)
          .then<void>(
            (secure) {
              if (_closed) {
                unawaited(secure.close());
              } else {
                _controller.add(RawSocketAdapter(secure));
              }
            },
            onError: (Object e) {
              AppLogger.d('TLS handshake failed: $e');
              raw.close();
            },
          )
          .whenComplete(() => _pending--),
    );
  }

  @override
  StreamSubscription<Socket> listen(
    void Function(Socket event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => _controller.stream.listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );

  @override
  int get port => _server.port;

  @override
  InternetAddress get address => _server.address;

  @override
  Future<ServerSocket> close() async {
    if (!_closed) {
      _closed = true;
      await _subscription?.cancel();
      await _server.close();
      await _controller.close();
    }
    return this;
  }
}

/// [Socket] sobre un [RawSocket] (también un [RawSecureSocket]), para
/// quien tiene el socket crudo y necesita un [Socket] (el cliente HTTP y el
/// servidor HTTP de dart:io). Lo que se escribe se guarda hasta que el socket
/// lo acepta; [close] cierra la escritura y [destroy] el socket.
class RawSocketAdapter extends Stream<Uint8List> implements Socket {
  /// Envuelve el socket crudo, que aún no tiene suscripción.
  RawSocketAdapter(this._raw) {
    _input = StreamController<Uint8List>(
      sync: true,
      onListen: _readOn,
      onPause: () => _raw.readEventsEnabled = false,
      onResume: _readOn,
      onCancel: () {
        _raw.readEventsEnabled = false;
        if (_writeClosed) _closeRaw();
      },
    );
    _raw
      ..readEventsEnabled = false
      ..writeEventsEnabled = false;
    _events = _raw.listen(
      _onEvent,
      onError: (Object error, StackTrace stackTrace) {
        if (!_input.isClosed) _input.addError(error, stackTrace);
        _finish(error);
      },
      onDone: _finish,
      cancelOnError: true,
    );
  }

  final RawSocket _raw;
  late final StreamController<Uint8List> _input;
  late final StreamSubscription<RawSocketEvent> _events;
  final List<Uint8List> _pending = [];
  int _offset = 0;
  Completer<void>? _flushed;
  final Completer<void> _done = Completer<void>();
  bool _closing = false;
  bool _writeClosed = false;
  bool _readClosed = false;
  bool _rawClosed = false;

  @override
  Encoding encoding = utf8;

  void _readOn() {
    if (_rawClosed) return;
    _raw.readEventsEnabled = true;
    _read();
  }

  void _onEvent(RawSocketEvent event) {
    switch (event) {
      case RawSocketEvent.read:
        _read();
      case RawSocketEvent.write:
        _write();
      case RawSocketEvent.readClosed:
        _readClosed = true;
        unawaited(_input.close());
        if (_writeClosed) _closeRaw();
      case RawSocketEvent.closed:
        _finish();
    }
  }

  void _read() {
    if (_rawClosed || !_input.hasListener || _input.isPaused) {
      if (!_rawClosed) _raw.readEventsEnabled = false;
      return;
    }
    final data = _raw.read();
    if (data != null && data.isNotEmpty) _input.add(data);
  }

  void _write() {
    try {
      while (_pending.isNotEmpty && !_rawClosed) {
        final chunk = _pending.first;
        _offset += _raw.write(chunk, _offset);
        if (_offset < chunk.length) {
          _raw.writeEventsEnabled = true;
          return;
        }
        _pending.removeAt(0);
        _offset = 0;
      }
    } on Object catch (e) {
      AppLogger.d('Socket write failed: $e');
      destroy();
      return;
    }
    _flushed?.complete();
    _flushed = null;
    if (_closing) _shutdownWrite();
  }

  void _shutdownWrite() {
    if (_writeClosed) return;
    _writeClosed = true;
    try {
      _raw.shutdown(SocketDirection.send);
    } on Object {
      // Ya estaba cerrado.
    }
    if (_readClosed || !_input.hasListener) _closeRaw();
    if (!_done.isCompleted) _done.complete();
  }

  void _closeRaw() {
    if (_rawClosed) return;
    _rawClosed = true;
    unawaited(_raw.close().then<void>((_) {}, onError: (_) {}));
  }

  void _finish([Object? error]) {
    _rawClosed = true;
    _pending.clear();
    _flushed?.complete();
    _flushed = null;
    if (!_input.isClosed) unawaited(_input.close());
    if (!_done.isCompleted) _done.complete();
    unawaited(_events.cancel());
  }

  @override
  StreamSubscription<Uint8List> listen(
    void Function(Uint8List event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => _input.stream.listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );

  @override
  void add(List<int> data) {
    if (_closing || _rawClosed || data.isEmpty) return;
    // Copia: quien escribe puede reusar su búfer.
    _pending.add(Uint8List.fromList(data));
    if (_pending.length == 1) _write();
  }

  @override
  void addError(Object error, [StackTrace? stackTrace]) => destroy();

  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    await for (final data in stream) {
      add(data);
    }
    await flush();
  }

  @override
  Future<void> flush() {
    if (_pending.isEmpty || _rawClosed) return Future<void>.value();
    return (_flushed ??= Completer<void>()).future;
  }

  @override
  Future<void> close() {
    _closing = true;
    if (_pending.isEmpty) _shutdownWrite();
    return _done.future;
  }

  @override
  Future<void> get done => _done.future;

  @override
  void destroy() {
    _closeRaw();
    _finish();
  }

  @override
  void write(Object? object) => add(encoding.encode('$object'));

  @override
  void writeAll(Iterable<Object?> objects, [String separator = '']) =>
      write(objects.join(separator));

  @override
  void writeln([Object? object = '']) => write('$object\n');

  @override
  void writeCharCode(int charCode) => write(String.fromCharCode(charCode));

  @override
  bool setOption(SocketOption option, bool enabled) =>
      _raw.setOption(option, enabled);

  @override
  Uint8List getRawOption(RawSocketOption option) => _raw.getRawOption(option);

  @override
  void setRawOption(RawSocketOption option) => _raw.setRawOption(option);

  @override
  int get port => _raw.port;

  @override
  int get remotePort => _raw.remotePort;

  @override
  InternetAddress get address => _raw.address;

  @override
  InternetAddress get remoteAddress => _raw.remoteAddress;
}
