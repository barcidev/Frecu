import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:frecu/core/network/p256.dart';
import 'package:frecu/core/network/tls_sockets.dart';

/// Identidad TLS del servidor de señalización local de un teléfono: un
/// certificado autofirmado P-256 nuevo por frecu y su clave privada, que
/// nunca sale del teléfono.
///
/// Nadie confía en el certificado por su firma: quien se conecta compara su
/// huella ([pin], SHA-256 del certificado en base64url sin relleno, 43
/// caracteres) con la de la invitación (`f` del QR, NFC, Bluetooth) o la de
/// la sucesión (`room_state`). Ver [TlsPin].
class TlsIdentity {
  TlsIdentity._(this.certificateDer, this._privateKeyDer)
    : pin = TlsPin.of(certificateDer);

  /// Genera una identidad nueva en este isolate.
  factory TlsIdentity.generateSync({DateTime? now, Random? random}) {
    final rng = random ?? Random.secure();
    final d = P256.randomScalar(rng);
    final q = P256.multiply(d);
    final at = (now ?? DateTime.now()).toUtc();
    // Positivo (primer bit en 0) y de 16 bytes.
    final serial = P256.bytesToInt([
      rng.nextInt(128),
      for (var i = 1; i < 16; i++) rng.nextInt(256),
    ]);
    final name = _Der.seq([
      _Der.set([
        _Der.seq([_Der.oid(_Der.commonName), _Der.utf8('Frecu')]),
      ]),
    ]);
    final algorithm = _Der.seq([_Der.oid(_Der.ecdsaWithSha256)]);
    final tbs = _Der.seq([
      _Der.explicit(0, _Der.integer(BigInt.two)),
      _Der.integer(serial),
      algorithm,
      name,
      _Der.seq([
        _Der.utcTime(at.subtract(_before)),
        _Der.utcTime(at.add(_after)),
      ]),
      name,
      _Der.seq([
        _Der.seq([_Der.oid(_Der.ecPublicKey), _Der.oid(_Der.prime256v1)]),
        _Der.bitString(q.uncompressed),
      ]),
    ]);
    final (r, s) = P256.sign(sha256.convert(tbs).bytes, d, rng);
    final certificate = _Der.seq([
      tbs,
      algorithm,
      _Der.bitString(_Der.seq([_Der.integer(r), _Der.integer(s)])),
    ]);
    final key = _Der.seq([
      _Der.integer(BigInt.one),
      _Der.octets(P256.intToBytes(d, 32)),
      _Der.explicit(0, _Der.oid(_Der.prime256v1)),
      _Der.explicit(1, _Der.bitString(q.uncompressed)),
    ]);
    return TlsIdentity._(certificate, key);
  }

  /// Certificado en DER.
  final Uint8List certificateDer;

  /// Clave privada en DER (SEC 1, `ECPrivateKey`).
  final Uint8List _privateKeyDer;

  /// Huella del certificado: SHA-256 en base64url sin relleno.
  final String pin;

  /// Vigencia del certificado: de un día antes (relojes adelantados) a 30
  /// días después; nadie la mira (se compara la huella), pero así el
  /// certificado es válido para cualquier verificador.
  static const Duration _before = Duration(days: 1);
  static const Duration _after = Duration(days: 30);

  /// Genera una identidad nueva en otro isolate (unas decenas de ms).
  static Future<TlsIdentity> generate() =>
      Isolate.run(TlsIdentity.generateSync);

  /// Contexto del servidor con este certificado y su clave.
  SecurityContext serverContext() => SecurityContext()
    ..useCertificateChainBytes(utf8.encode(_pem('CERTIFICATE', certificateDer)))
    ..usePrivateKeyBytes(utf8.encode(_pem('EC PRIVATE KEY', _privateKeyDer)));

  static String _pem(String label, List<int> der) {
    final body = base64.encode(der);
    final lines = [
      for (var i = 0; i < body.length; i += 64)
        body.substring(i, min(i + 64, body.length)),
    ];
    return '-----BEGIN $label-----\n${lines.join('\n')}\n-----END $label-----\n';
  }
}

/// Huellas de certificado (`pin`) y el cliente que las exige.
abstract final class TlsPin {
  static final RegExp _pattern = RegExp(r'^[A-Za-z0-9_-]{43}$');

  /// Huella de un certificado en DER: SHA-256 en base64url sin relleno.
  static String of(List<int> der) =>
      base64Url.encode(sha256.convert(der).bytes).replaceAll('=', '');

  /// Si [value] tiene la forma de una huella.
  static bool isValid(String? value) =>
      value != null && _pattern.hasMatch(value);

  /// Cliente HTTP para el WebSocket seguro (`wss`) de un servidor local: sin
  /// raíces de confianza, así que todo certificado pasa por la huella. Con
  /// [pin] (o [anyOf]), solo acepta un certificado con esa huella (o con
  /// una de ellas); sin ninguna (quien llega por mDNS o por IP), acepta el
  /// primero que vea (TOFU). [onSeen] recibe la
  /// huella del certificado aceptado, para exigirla al reconectar.
  ///
  /// El socket lo abre el propio cliente ([HttpClient.connectionFactory]):
  /// primero TCP y luego el apretón TLS, y cancelar la conexión (al vencer
  /// [connectionTimeout] o al cerrar el cliente con `force`) destruye el
  /// socket aunque el otro lado acepte TCP y nunca conteste el apretón. Sin
  /// proxy: el servidor está en la red local.
  static HttpClient client({
    String? pin,
    Set<String> anyOf = const {},
    void Function(String pin)? onSeen,
    Duration? connectionTimeout,
  }) {
    final allowed = {?pin, ...anyOf};
    bool accepts(X509Certificate certificate) {
      final seen = of(certificate.der);
      final ok = allowed.isEmpty || allowed.any((pin) => _equals(seen, pin));
      if (ok) onSeen?.call(seen);
      return ok;
    }

    // Sin `HttpOverrides`: este cliente solo habla con un teléfono de la
    // red local y la confianza la da la huella, no un proxy ni otro
    // verificador (las pruebas de widgets también simulan HttpClient).
    final client = HttpOverrides.runWithHttpOverrides(
      HttpClient.new,
      _DirectHttp(),
    );
    return client
      ..connectionTimeout = connectionTimeout
      ..findProxy = ((_) => 'DIRECT')
      ..connectionFactory = (uri, proxyHost, proxyPort) async {
        // Sobre el socket crudo: `SecureSocket.secure` lo suelta y ya no se
        // podría cerrar a mitad del apretón.
        final tcp = await RawSocket.startConnect(uri.host, uri.port);
        RawSocket? raw;
        var cancelled = false;
        final secure = tcp.socket.then((socket) async {
          raw = socket;
          if (cancelled) {
            await socket.close();
            throw const SocketException('Connection cancelled');
          }
          // SecurityContext() no trae raíces de confianza: todo certificado
          // pasa por la huella.
          final tls = await RawSecureSocket.secure(
            socket,
            context: SecurityContext(),
            onBadCertificate: accepts,
          );
          return RawSocketAdapter(tls);
        });
        return ConnectionTask.fromSocket(secure, () {
          cancelled = true;
          tcp.cancel();
          unawaited(raw?.close());
        });
      };
  }

  /// Compara en tiempo constante.
  static bool _equals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}

/// Sin reemplazos: el [HttpClient] de dart:io tal cual.
final class _DirectHttp extends HttpOverrides {}

/// Codificación DER mínima (X.690) para el certificado y la clave.
abstract final class _Der {
  static const String commonName = '2.5.4.3';
  static const String ecPublicKey = '1.2.840.10045.2.1';
  static const String prime256v1 = '1.2.840.10045.3.1.7';
  static const String ecdsaWithSha256 = '1.2.840.10045.4.3.2';

  static Uint8List _tlv(int tag, List<int> value) {
    final length = value.length;
    final header = <int>[tag];
    if (length < 0x80) {
      header.add(length);
    } else {
      final bytes = <int>[];
      for (var rest = length; rest > 0; rest >>= 8) {
        bytes.insert(0, rest & 0xff);
      }
      header
        ..add(0x80 | bytes.length)
        ..addAll(bytes);
    }
    return Uint8List.fromList([...header, ...value]);
  }

  static Uint8List seq(List<List<int>> items) =>
      _tlv(0x30, [for (final item in items) ...item]);

  static Uint8List set(List<List<int>> items) =>
      _tlv(0x31, [for (final item in items) ...item]);

  static Uint8List explicit(int tag, List<int> inner) =>
      _tlv(0xa0 | tag, inner);

  static Uint8List integer(BigInt value) {
    final bytes = <int>[];
    for (var rest = value; rest > BigInt.zero; rest >>= 8) {
      bytes.insert(0, (rest & BigInt.from(0xff)).toInt());
    }
    if (bytes.isEmpty || bytes.first & 0x80 != 0) bytes.insert(0, 0);
    return _tlv(0x02, bytes);
  }

  static Uint8List octets(List<int> value) => _tlv(0x04, value);

  static Uint8List bitString(List<int> value) => _tlv(0x03, [0, ...value]);

  static Uint8List utf8(String value) =>
      _tlv(0x0c, const Utf8Encoder().convert(value));

  static Uint8List utcTime(DateTime at) {
    String two(int v) => v.toString().padLeft(2, '0');
    final text =
        '${two(at.year % 100)}${two(at.month)}${two(at.day)}'
        '${two(at.hour)}${two(at.minute)}${two(at.second)}Z';
    return _tlv(0x17, ascii.encode(text));
  }

  static Uint8List oid(String dotted) {
    final parts = dotted.split('.').map(int.parse).toList();
    final bytes = <int>[parts[0] * 40 + parts[1]];
    for (final part in parts.skip(2)) {
      final chunk = <int>[part & 0x7f];
      for (var rest = part >> 7; rest > 0; rest >>= 7) {
        chunk.insert(0, 0x80 | (rest & 0x7f));
      }
      bytes.addAll(chunk);
    }
    return _tlv(0x06, bytes);
  }
}
