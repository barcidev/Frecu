import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:frecu/features/lobby/domain/entities/nearby_room.dart';
import 'package:frecu/features/room/domain/entities/room_note.dart';

/// Claves derivadas de una sesión de invitación BLE (PIN + nonce efímero).
final class BluetoothInviteKeys {
  /// Crea el juego de claves derivadas para [nonce].
  const BluetoothInviteKeys({
    required this.nonce,
    required this.authKey,
    required this.encKey,
    required this.macKey,
    required this.unlockProof,
  });

  /// Nonce efímero de 16 bytes en hexadecimal (32 caracteres).
  final String nonce;

  /// Clave de autenticación para la prueba de desbloqueo.
  final List<int> authKey;

  /// Clave de cifrado CTR para el cuerpo de la invitación.
  final List<int> encKey;

  /// Clave HMAC-SHA256 para autenticar IV y texto cifrado.
  final List<int> macKey;

  /// Prueba HMAC-SHA256 de 32 bytes que escribe el invitado en `inviteUuid`.
  final List<int> unlockProof;
}

/// Protocolo de la invitación por Bluetooth (BLE).
///
/// El anfitrión anuncia el servicio [serviceUuid] y sirve dos
/// características:
/// - [infoUuid] (lectura): la frecu en JSON, sin nada secreto
///   (`{"v":1,"r":roomId,"name":…,"n":semitono,"nonce":…}`), para listarla
///   en «Cercanas» y anunciar el nonce efímero de la sesión.
/// - [inviteUuid] (escritura y lectura): el invitado escribe una prueba
///   HMAC-SHA256 derivada del PIN y el nonce (nunca el PIN en claro); si
///   coincide, el anfitrión acepta la escritura y sirve la invitación cifrada
///   con Encrypt-then-MAC (IV aleatorio + keystream HMAC-CTR + tag
///   HMAC-SHA256) para que ni el PIN ni la clave Wi-Fi viajen en claro.
abstract final class BluetoothInviteProtocol {
  /// Versión del protocolo.
  static const int version = 1;

  /// Longitud en bytes del nonce efímero.
  static const int nonceBytes = 16;

  static const int _ivBytes = 16;
  static const int _tagBytes = 32;
  static const int _pbkdf2Iterations = 4096;
  static final RegExp _noncePattern = RegExp(r'^[0-9a-f]{32}$');

  /// Servicio de Frecu.
  static const String serviceUuid = '51b1b2c2-069a-488c-94c8-c469ede80001';

  /// Característica con los datos públicos de la frecu.
  static const String infoUuid = '51b1b2c2-069a-488c-94c8-c469ede80002';

  /// Característica del código y la invitación.
  static const String inviteUuid = '51b1b2c2-069a-488c-94c8-c469ede80003';

  /// Genera un nonce aleatorio de 16 bytes en hexadecimal en minúsculas.
  static String generateNonce([Random? random]) {
    final rng = random ?? Random.secure();
    final buffer = StringBuffer();
    for (var i = 0; i < nonceBytes; i++) {
      buffer.write(rng.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }

  /// Datos públicos de la frecu.
  static List<int> encodeInfo({
    required String roomId,
    required String name,
    RoomNote? note,
    String? nonce,
  }) => utf8.encode(
    jsonEncode({
      'v': version,
      'r': roomId,
      'name': name,
      if (note != null) 'n': note.semitone,
      if (nonce != null) 'nonce': nonce,
    }),
  );

  /// La frecu de [bytes] encontrada en el anfitrión [bluetoothId], o nula si
  /// no se entiende o es de otra versión.
  static NearbyRoom? decodeInfo(
    List<int> bytes, {
    required String bluetoothId,
  }) {
    try {
      final json = jsonDecode(utf8.decode(bytes));
      if (json is! Map<String, dynamic>) return null;
      final roomId = json['r'];
      final name = json['name'];
      if (json['v'] != version || roomId is! String || roomId.isEmpty) {
        return null;
      }
      final semitone = json['n'];
      return NearbyRoom(
        roomId: roomId,
        name: name is String ? name : '',
        hostAddress: '',
        port: 0,
        note: RoomNote.tryFromSemitone(semitone is int ? semitone : null),
        bluetoothId: bluetoothId,
      );
    } on FormatException {
      return null;
    }
  }

  /// Extrae el nonce efímero de 32 hex de [bytes] (`_info`), o nulo si falta
  /// o no tiene formato válido.
  static String? decodeNonce(List<int> bytes) {
    try {
      final json = jsonDecode(utf8.decode(bytes));
      if (json is! Map<String, dynamic> || json['v'] != version) return null;
      final nonce = json['nonce'];
      if (nonce is! String || !_noncePattern.hasMatch(nonce)) return null;
      return nonce;
    } on FormatException {
      return null;
    }
  }

  /// Deriva las claves de autenticación, cifrado e integridad a partir de
  /// [accessCode] y [nonce] mediante PBKDF2-HMAC-SHA256.
  static BluetoothInviteKeys deriveKeys({
    required String accessCode,
    required String nonce,
  }) {
    final material = _pbkdf2Sha256(
      password: utf8.encode(accessCode.trim()),
      salt: utf8.encode('frecu-ble-v1:$nonce'),
      iterations: _pbkdf2Iterations,
      length: 96,
    );
    final authKey = List<int>.unmodifiable(material.sublist(0, 32));
    final encKey = List<int>.unmodifiable(material.sublist(32, 64));
    final macKey = List<int>.unmodifiable(material.sublist(64, 96));
    final proof = List<int>.unmodifiable(
      Hmac(
        sha256,
        authKey,
      ).convert(utf8.encode('frecu-ble-unlock:$nonce')).bytes,
    );
    return BluetoothInviteKeys(
      nonce: nonce,
      authKey: authKey,
      encKey: encKey,
      macKey: macKey,
      unlockProof: proof,
    );
  }

  /// Calcula la prueba HMAC-SHA256 de 32 bytes para desbloquear `_invite`.
  static List<int> unlockProof({
    required String accessCode,
    required String nonce,
  }) => deriveKeys(accessCode: accessCode, nonce: nonce).unlockProof;

  /// Cifra [plaintext] con IV aleatorio de 16 bytes + CTR-HMAC-SHA256 y
  /// añade una etiqueta HMAC-SHA256 de 32 bytes (Encrypt-then-MAC).
  static Uint8List encryptInvite({
    required List<int> plaintext,
    required BluetoothInviteKeys keys,
    Random? random,
  }) {
    final rng = random ?? Random.secure();
    final iv = Uint8List(_ivBytes);
    for (var i = 0; i < _ivBytes; i++) {
      iv[i] = rng.nextInt(256);
    }
    final ciphertext = _ctrXor(plaintext, encKey: keys.encKey, iv: iv);
    final tag = _computeTag(
      macKey: keys.macKey,
      nonce: keys.nonce,
      iv: iv,
      ciphertext: ciphertext,
    );
    final out = Uint8List(_ivBytes + ciphertext.length + _tagBytes)
      ..setRange(0, _ivBytes, iv)
      ..setRange(_ivBytes, _ivBytes + ciphertext.length, ciphertext)
      ..setRange(
        _ivBytes + ciphertext.length,
        _ivBytes + ciphertext.length + _tagBytes,
        tag,
      );
    return out;
  }

  /// Verifica la etiqueta HMAC en tiempo constante y descifra [payload], o
  /// devuelve `null` si está truncado o manipulado.
  static Uint8List? decryptInvite(
    List<int> payload, {
    required BluetoothInviteKeys keys,
  }) {
    if (payload.length < _ivBytes + _tagBytes) return null;
    final cipherEnd = payload.length - _tagBytes;
    final iv = payload.sublist(0, _ivBytes);
    final ciphertext = payload.sublist(_ivBytes, cipherEnd);
    final tag = payload.sublist(cipherEnd);
    final expectedTag = _computeTag(
      macKey: keys.macKey,
      nonce: keys.nonce,
      iv: iv,
      ciphertext: ciphertext,
    );
    if (!constantTimeEquals(tag, expectedTag)) return null;
    return _ctrXor(ciphertext, encKey: keys.encKey, iv: iv);
  }

  /// Compara dos listas de bytes en tiempo constante.
  static bool constantTimeEquals(List<int> a, List<int> b) {
    var diff = a.length ^ b.length;
    final len = a.length < b.length ? a.length : b.length;
    for (var i = 0; i < len; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  static List<int> _computeTag({
    required List<int> macKey,
    required String nonce,
    required List<int> iv,
    required List<int> ciphertext,
  }) {
    final prefix = utf8.encode('frecu-ble-invite:$nonce:');
    final data = Uint8List(prefix.length + iv.length + ciphertext.length)
      ..setRange(0, prefix.length, prefix)
      ..setRange(prefix.length, prefix.length + iv.length, iv)
      ..setRange(
        prefix.length + iv.length,
        prefix.length + iv.length + ciphertext.length,
        ciphertext,
      );
    return Hmac(sha256, macKey).convert(data).bytes;
  }

  static Uint8List _ctrXor(
    List<int> input, {
    required List<int> encKey,
    required List<int> iv,
  }) {
    final output = Uint8List(input.length);
    final hmac = Hmac(sha256, encKey);
    final blockInput = Uint8List(iv.length + 4)..setRange(0, iv.length, iv);
    var offset = 0;
    var counter = 0;
    while (offset < input.length) {
      blockInput[iv.length] = (counter >> 24) & 0xff;
      blockInput[iv.length + 1] = (counter >> 16) & 0xff;
      blockInput[iv.length + 2] = (counter >> 8) & 0xff;
      blockInput[iv.length + 3] = counter & 0xff;
      final keystream = hmac.convert(blockInput).bytes;
      final remaining = input.length - offset;
      final chunk = remaining < keystream.length ? remaining : keystream.length;
      for (var i = 0; i < chunk; i++) {
        output[offset + i] = input[offset + i] ^ keystream[i];
      }
      offset += chunk;
      counter++;
    }
    return output;
  }

  static Uint8List _pbkdf2Sha256({
    required List<int> password,
    required List<int> salt,
    required int iterations,
    required int length,
  }) {
    const hashLen = 32;
    final blocks = (length + hashLen - 1) ~/ hashLen;
    final out = Uint8List(blocks * hashLen);
    final hmac = Hmac(sha256, password);
    final saltBlock = Uint8List(salt.length + 4)
      ..setRange(0, salt.length, salt);
    for (var block = 1; block <= blocks; block++) {
      saltBlock[salt.length] = (block >> 24) & 0xff;
      saltBlock[salt.length + 1] = (block >> 16) & 0xff;
      saltBlock[salt.length + 2] = (block >> 8) & 0xff;
      saltBlock[salt.length + 3] = block & 0xff;
      var u = hmac.convert(saltBlock).bytes;
      final t = Uint8List.fromList(u);
      for (var i = 1; i < iterations; i++) {
        u = hmac.convert(u).bytes;
        for (var j = 0; j < hashLen; j++) {
          t[j] ^= u[j];
        }
      }
      out.setRange((block - 1) * hashLen, block * hashLen, t);
    }
    return out.sublist(0, length);
  }
}

final class _CentralAttempts {
  final List<DateTime> failures = [];
  DateTime? lockedUntil;

  /// Si ya no hay nada que recordar: sin fallos en [window] ni bloqueo.
  bool isIdle(DateTime now, Duration window) {
    failures.removeWhere((at) => now.difference(at) >= window);
    final until = lockedUntil;
    return failures.isEmpty && (until == null || !now.isBefore(until));
  }
}

/// Limita los intentos fallidos que acepta el anfitrión por Bluetooth: por
/// cada central (`centralId`), tras [maxFailures] en [window] rechaza a esa
/// central durante [lockout]; y por toda la frecu, tras [maxRoomFailures]
/// de cualquier central en [roomWindow] rechaza a todas durante
/// [roomPause] (una central puede cambiar de id a voluntad).
///
/// Las centrales con fallos recientes o bloqueadas nunca se olvidan para
/// hacer sitio: con [maxTrackedCentrals] así, una central nueva se rechaza
/// (inundar con ids nuevos no desaloja ningún bloqueo).
class BluetoothUnlockGate {
  /// Crea el límite; [now] reemplaza al reloj y [roomFailureLimit] al tope
  /// de toda la frecu en pruebas.
  BluetoothUnlockGate({
    DateTime Function()? now,
    this.roomFailureLimit = maxRoomFailures,
  }) : _now = now ?? DateTime.now;

  /// Códigos o pruebas equivocados permitidos en [window].
  static const int maxFailures = 5;

  /// Ventana en la que se cuentan los fallos.
  static const Duration window = Duration(seconds: 30);

  /// Cuánto tiempo queda bloqueada una central al superar [maxFailures].
  static const Duration lockout = Duration(seconds: 30);

  /// Fallos de todas las centrales en [roomWindow] que pausan la frecu,
  /// como el Worker (`ROOM_REJECT_LIMIT`).
  static const int maxRoomFailures = 15;

  /// Ventana de los fallos de toda la frecu.
  static const Duration roomWindow = Duration(seconds: 60);

  /// Cuánto rechaza a todas las centrales al llegar a [maxRoomFailures].
  static const Duration roomPause = Duration(seconds: 30);

  /// Número máximo de centrales rastreadas simultáneamente en memoria.
  static const int maxTrackedCentrals = 64;

  /// Fallos de toda la frecu en [roomWindow] que la pausan.
  final int roomFailureLimit;

  final DateTime Function() _now;
  final Map<String, _CentralAttempts> _states = {};
  final List<DateTime> _roomFailures = [];
  DateTime? _pausedUntil;

  /// Cantidad de centrales actualmente registradas en el gate.
  int get trackedCount => _states.length;

  /// Si [code] abre la frecu de código [accessCode]; cuenta el fallo para
  /// [centralId] si no coincide.
  bool check(
    String code, {
    required String accessCode,
    String centralId = '',
  }) => checkProof(
    utf8.encode(code),
    expected: utf8.encode(accessCode),
    centralId: centralId,
  );

  /// Verifica [proof] contra [expected] en tiempo constante para [centralId],
  /// aplicando el límite de fallos por central y el de toda la frecu.
  bool checkProof(
    List<int> proof, {
    required List<int> expected,
    String centralId = '',
  }) {
    final now = _now();
    final paused = _pausedUntil;
    if (paused != null && now.isBefore(paused)) return false;
    _pausedUntil = null;
    final state = _stateFor(centralId, now);
    if (state == null) return false;
    final until = state.lockedUntil;
    if (until != null && now.isBefore(until)) return false;
    state.lockedUntil = null;
    if (BluetoothInviteProtocol.constantTimeEquals(proof, expected)) {
      return true;
    }
    state.failures
      ..removeWhere((at) => now.difference(at) >= window)
      ..add(now);
    if (state.failures.length >= maxFailures) {
      state.failures.clear();
      state.lockedUntil = now.add(lockout);
    }
    _countRoomFailure(now);
    return false;
  }

  void _countRoomFailure(DateTime now) {
    _roomFailures
      ..removeWhere((at) => now.difference(at) >= roomWindow)
      ..add(now);
    if (_roomFailures.length >= roomFailureLimit) {
      _roomFailures.clear();
      _pausedUntil = now.add(roomPause);
    }
  }

  /// El registro de [centralId]; si es nueva y no hay sitio ni olvidando a
  /// las centrales sin fallos recientes ni bloqueo, nulo.
  _CentralAttempts? _stateFor(String centralId, DateTime now) {
    final existing = _states[centralId];
    if (existing != null) return existing;
    if (_states.length >= maxTrackedCentrals) {
      _states.removeWhere((_, state) => state.isIdle(now, window));
      if (_states.length >= maxTrackedCentrals) return null;
    }
    return _states[centralId] = _CentralAttempts();
  }

  /// Olvida todos los fallos y bloqueos (frecu nueva).
  void reset() {
    _states.clear();
    _roomFailures.clear();
    _pausedUntil = null;
  }
}
