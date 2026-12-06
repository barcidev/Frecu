import 'dart:math';
import 'dart:typed_data';

/// Curva P-256 (secp256r1, FIPS 186-4 D.1.2.3) y ECDSA con SHA-256, lo justo
/// para el certificado autofirmado de cada frecu (`TlsIdentity`).
///
/// El apretón TLS lo firma BoringSSL (dart:io) con la clave privada; aquí
/// solo se calcula la clave pública que va en el certificado (BoringSSL
/// rechaza un certificado que no corresponde a su clave) y la firma del
/// propio certificado, que nadie usa para confiar: quien se conecta compara
/// el SHA-256 del certificado con la huella de la invitación. Los escalares
/// salen de [Random.secure] por muestreo con rechazo (sin sesgo). No es de
/// tiempo constante: corre una vez por frecu, en el propio teléfono.
abstract final class P256 {
  /// Primo del cuerpo.
  static final BigInt p = BigInt.parse(
    'ffffffff00000001000000000000000000000000ffffffffffffffffffffffff',
    radix: 16,
  );

  /// Orden del grupo.
  static final BigInt n = BigInt.parse(
    'ffffffff00000000ffffffffffffffffbce6faada7179e84f3b9cac2fc632551',
    radix: 16,
  );

  /// Coeficiente `b` (`a` es −3).
  static final BigInt b = BigInt.parse(
    '5ac635d8aa3a93e7b3ebbd55769886bc651d06b0cc53b0f63bce3c3e27d2604b',
    radix: 16,
  );

  /// Generador.
  static final EcPoint g = EcPoint(
    BigInt.parse(
      '6b17d1f2e12c4247f8bce6e563a440f277037d812deb33a0f4a13945d898c296',
      radix: 16,
    ),
    BigInt.parse(
      '4fe342e2fe1a7f9b8ee7eb4a7c0f9e162bce33576b315ececbb6406837bf51f5',
      radix: 16,
    ),
  );

  /// Un escalar uniforme en `[1, n − 1]`.
  static BigInt randomScalar([Random? random]) {
    final rng = random ?? Random.secure();
    while (true) {
      final bytes = Uint8List(32);
      for (var i = 0; i < bytes.length; i++) {
        bytes[i] = rng.nextInt(256);
      }
      final k = bytesToInt(bytes);
      if (k > BigInt.zero && k < n) return k;
    }
  }

  /// [k] · [point] (por defecto, el generador).
  static EcPoint multiply(BigInt k, [EcPoint? point]) {
    final base = _Jacobian.fromAffine(point ?? g);
    var acc = _Jacobian.infinity;
    for (var i = k.bitLength - 1; i >= 0; i--) {
      acc = acc.doubled();
      if ((k >> i).isOdd) acc = acc.plus(base);
    }
    return acc.toAffine();
  }

  /// [a] + [c] (para verificar firmas).
  static EcPoint add(EcPoint a, EcPoint c) =>
      _Jacobian.fromAffine(a).plus(_Jacobian.fromAffine(c)).toAffine();

  /// Si [point] está en la curva.
  static bool isOnCurve(EcPoint point) {
    if (point.isInfinity) return false;
    final x = point.x;
    final y = point.y;
    return (y * y - (x * x * x - BigInt.from(3) * x + b)) % p == BigInt.zero;
  }

  /// Firma ECDSA (`r`, `s`) de [digest] (SHA-256, 32 bytes) con la clave
  /// privada [d] y un `k` nuevo de [Random.secure].
  static (BigInt, BigInt) sign(List<int> digest, BigInt d, [Random? random]) {
    final e = bytesToInt(digest);
    while (true) {
      final k = randomScalar(random);
      final r = multiply(k).x % n;
      if (r == BigInt.zero) continue;
      final s = (k.modInverse(n) * (e + r * d)) % n;
      if (s == BigInt.zero) continue;
      return (r, s);
    }
  }

  /// Si (`r`, `s`) es una firma ECDSA de [digest] con la clave pública [q].
  static bool verify(List<int> digest, (BigInt, BigInt) signature, EcPoint q) {
    final (r, s) = signature;
    if (r <= BigInt.zero || r >= n || s <= BigInt.zero || s >= n) return false;
    final e = bytesToInt(digest);
    final w = s.modInverse(n);
    final point = add(multiply(e * w % n), multiply(r * w % n, q));
    return !point.isInfinity && point.x % n == r;
  }

  /// Entero sin signo de [bytes] en big-endian.
  static BigInt bytesToInt(List<int> bytes) {
    var value = BigInt.zero;
    for (final byte in bytes) {
      value = (value << 8) | BigInt.from(byte);
    }
    return value;
  }

  /// [value] en big-endian con [length] bytes.
  static Uint8List intToBytes(BigInt value, int length) {
    final out = Uint8List(length);
    var rest = value;
    for (var i = length - 1; i >= 0; i--) {
      out[i] = (rest & _byteMask).toInt();
      rest = rest >> 8;
    }
    return out;
  }

  static final BigInt _byteMask = BigInt.from(0xff);
}

/// Punto afín de P-256; [isInfinity] es el neutro.
class EcPoint {
  /// Crea el punto (`x`, `y`).
  EcPoint(this.x, this.y) : isInfinity = false;

  EcPoint._infinity() : x = BigInt.zero, y = BigInt.zero, isInfinity = true;

  /// El neutro.
  static final EcPoint infinity = EcPoint._infinity();

  /// Coordenada x.
  final BigInt x;

  /// Coordenada y.
  final BigInt y;

  /// Si es el punto en el infinito.
  final bool isInfinity;

  /// Forma sin comprimir de SEC 1: `04 || X || Y` (65 bytes).
  Uint8List get uncompressed => Uint8List.fromList([
    4,
    ...P256.intToBytes(x, 32),
    ...P256.intToBytes(y, 32),
  ]);
}

/// Punto en coordenadas jacobianas (X/Z², Y/Z³); Z = 0 es el infinito.
class _Jacobian {
  const _Jacobian(this.x, this.y, this.z);

  factory _Jacobian.fromAffine(EcPoint point) =>
      point.isInfinity ? infinity : _Jacobian(point.x, point.y, BigInt.one);

  static final _Jacobian infinity = _Jacobian(
    BigInt.one,
    BigInt.one,
    BigInt.zero,
  );

  final BigInt x;
  final BigInt y;
  final BigInt z;

  bool get isInfinity => z == BigInt.zero;

  static BigInt _m(BigInt v) => v % P256.p;

  /// 2·P con a = −3 (dbl-2001-b).
  _Jacobian doubled() {
    if (isInfinity || y == BigInt.zero) return infinity;
    final delta = _m(z * z);
    final gamma = _m(y * y);
    final beta = _m(x * gamma);
    final alpha = _m(BigInt.from(3) * (x - delta) * (x + delta));
    final x3 = _m(alpha * alpha - BigInt.from(8) * beta);
    final z3 = _m((y + z) * (y + z) - gamma - delta);
    final y3 = _m(
      alpha * (BigInt.from(4) * beta - x3) - BigInt.from(8) * gamma * gamma,
    );
    return _Jacobian(x3, y3, z3);
  }

  /// P + Q (add-2007-bl).
  _Jacobian plus(_Jacobian other) {
    if (isInfinity) return other;
    if (other.isInfinity) return this;
    final z1z1 = _m(z * z);
    final z2z2 = _m(other.z * other.z);
    final u1 = _m(x * z2z2);
    final u2 = _m(other.x * z1z1);
    final s1 = _m(y * other.z * z2z2);
    final s2 = _m(other.y * z * z1z1);
    final h = _m(u2 - u1);
    final r = _m(BigInt.two * (s2 - s1));
    if (h == BigInt.zero) return r == BigInt.zero ? doubled() : infinity;
    final i = _m(BigInt.from(4) * h * h);
    final j = _m(h * i);
    final v = _m(u1 * i);
    final x3 = _m(r * r - j - BigInt.two * v);
    final y3 = _m(r * (v - x3) - BigInt.two * s1 * j);
    final z3 = _m(((z + other.z) * (z + other.z) - z1z1 - z2z2) * h);
    return _Jacobian(x3, y3, z3);
  }

  EcPoint toAffine() {
    if (isInfinity) return EcPoint.infinity;
    final zInv = z.modInverse(P256.p);
    final zInv2 = _m(zInv * zInv);
    return EcPoint(_m(x * zInv2), _m(y * zInv2 * zInv));
  }
}
