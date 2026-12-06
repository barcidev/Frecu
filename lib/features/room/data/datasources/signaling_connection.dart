import 'dart:convert';

import 'package:frecu/core/logging/app_logger.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Compara dos cadenas UTF-8 en tiempo constante para evitar filtraciones por
/// tiempo al verificar códigos de acceso o tokens de sesión.
bool constantTimeStringEquals(String a, String b) {
  final bytesA = utf8.encode(a);
  final bytesB = utf8.encode(b);
  var diff = bytesA.length ^ bytesB.length;
  final len = bytesA.length < bytesB.length ? bytesA.length : bytesB.length;
  for (var i = 0; i < len; i++) {
    diff |= bytesA[i] ^ bytesB[i];
  }
  return diff == 0;
}

/// Una conexión de un participante con el servidor de señalización, sea cual
/// sea su transporte: un WebSocket de la red local o un invitado que llega
/// por el relé de la nube.
abstract interface class SignalingConnection {
  /// Mensajes de texto que manda el participante; termina al cerrarse.
  Stream<Object?> get incoming;

  /// Clave del origen para el bloqueo por códigos incorrectos (la IP en la
  /// red local, un resumen de la IP por internet), o `null` si no se conoce.
  String? get remoteKey;

  /// Si llega por internet (el relé de la nube) y no por la red local.
  bool get remote;

  /// Si el punto de encuentro confirmó que la conexión proviene de un
  /// navegador web (`open.w == true`), independiente de lo que declare `join`.
  bool get web;

  /// Manda un mensaje de texto al participante.
  void send(String data);

  /// Confirma al transporte (si aplica, como el relé en la nube) que el
  /// participante superó la validación del código de acceso (`welcome`).
  void admit();

  /// Cierra la conexión.
  Future<void> close();
}

/// [SignalingConnection] sobre un WebSocket aceptado por el servidor local.
class LocalConnection implements SignalingConnection {
  /// Envuelve [_channel], que llega desde [remoteKey].
  LocalConnection(this._channel, this.remoteKey);

  final WebSocketChannel _channel;

  @override
  final String? remoteKey;

  @override
  bool get remote => false;

  @override
  bool get web => false;

  @override
  Stream<Object?> get incoming => _channel.stream;

  @override
  void send(String data) => _channel.sink.add(data);

  @override
  void admit() {}

  @override
  Future<void> close() async => _channel.sink.close();
}

/// Motivos de rechazo del `join` (`rejected.reason` del protocolo).
abstract final class RejectReason {
  /// La frecu ya tiene 6 personas.
  static const String roomFull = 'roomFull';

  /// Código de acceso incorrecto (o demasiados intentos fallidos).
  static const String invalidAccessCode = 'invalidAccessCode';

  /// El `join` habla otra versión del protocolo.
  static const String versionMismatch = 'versionMismatch';

  /// El `join` conoce un turno mayor que el de este servidor: otra persona
  /// ya tomó la frecu.
  static const String staleTerm = 'stale_term';
}

/// Bloqueo por códigos incorrectos: tras [maxAttempts] desde una misma
/// dirección en [lockout], esa dirección queda bloqueada hasta que pase; y,
/// como el Worker (`cloud/src/room_auth.ts`), tras [roomMaxRejects] de
/// cualquier dirección en [roomWindow], la frecu entera deja de aceptar
/// `join` nuevos durante [roomPause] (con el código de 4 cifras, muchas
/// direcciones no bastan para adivinarlo). Quien vuelve a su lugar
/// ([admits] con `returning`) no queda en pausa.
class CodeGuard {
  /// Crea el bloqueo con su umbral y su duración.
  CodeGuard({
    required this.maxAttempts,
    required this.lockout,
    this.roomMaxRejects = 15,
    this.roomWindow = const Duration(seconds: 60),
    this.roomPause = const Duration(seconds: 30),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  /// Códigos incorrectos que se toleran desde una misma dirección.
  final int maxAttempts;

  /// Tiempo que una dirección queda bloqueada tras agotar los intentos.
  final Duration lockout;

  /// Códigos incorrectos de toda la frecu en [roomWindow] que la pausan.
  final int roomMaxRejects;

  /// Ventana de los códigos incorrectos de toda la frecu.
  final Duration roomWindow;

  /// Cuánto dura la pausa de la frecu.
  final Duration roomPause;

  /// Reloj del bloqueo (`DateTime.now`, salvo en pruebas).
  final DateTime Function() _now;

  final Map<String, List<DateTime>> _failed = {};
  final List<DateTime> _roomRejects = [];
  DateTime? _pausedUntil;

  /// Direcciones con intentos fallidos aún vigentes.
  int get trackedAddresses => _failed.length;

  /// Si la frecu está en pausa por demasiados códigos incorrectos.
  bool get paused {
    final until = _pausedUntil;
    return until != null && _now().isBefore(until);
  }

  /// Si [address] no está bloqueada, la frecu no está en pausa (salvo para
  /// quien vuelve a su lugar, [returning]) y trae el código [expected]; si
  /// trae otro, cuenta el intento para la dirección y para la frecu. Antes
  /// olvida los intentos vencidos de todas las direcciones, para que el
  /// registro no crezca en una frecu larga.
  bool admits(
    String? address,
    String code, {
    required String expected,
    bool returning = false,
  }) {
    _prune();
    if (_isLockedOut(address)) {
      AppLogger.w('Too many wrong access codes from $address');
      return false;
    }
    if (!returning && paused) {
      AppLogger.w('Room paused after too many wrong access codes');
      return false;
    }
    if (constantTimeStringEquals(code, expected)) return true;
    final now = _now();
    if (address != null) (_failed[address] ??= []).add(now);
    _countRoomReject(now);
    return false;
  }

  /// Olvida los intentos y la pausa (frecu nueva).
  void clear() {
    _failed.clear();
    _roomRejects.clear();
    _pausedUntil = null;
  }

  void _countRoomReject(DateTime now) {
    final since = now.subtract(roomWindow);
    _roomRejects
      ..removeWhere((at) => !at.isAfter(since))
      ..add(now);
    if (_roomRejects.length >= roomMaxRejects) {
      _roomRejects.clear();
      _pausedUntil = now.add(roomPause);
      AppLogger.w('Pausing new joins for $roomPause');
    }
  }

  /// Quita los intentos anteriores a [lockout] y las direcciones sin
  /// intentos vigentes.
  void _prune() {
    final since = _now().subtract(lockout);
    _failed.removeWhere((_, attempts) {
      attempts.removeWhere((at) => at.isBefore(since));
      return attempts.isEmpty;
    });
  }

  bool _isLockedOut(String? address) {
    if (address == null) return false;
    return (_failed[address]?.length ?? 0) >= maxAttempts;
  }
}
