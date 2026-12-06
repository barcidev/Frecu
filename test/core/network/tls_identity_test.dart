// Señalización local sobre TLS: CUANDO se abre una frecu ENTONCES el
// teléfono genera un certificado P-256 autofirmado nuevo, dart:io lo acepta
// como servidor y quien se conecta con su huella entra; con otra huella, no;
// sin huella (TOFU) entra y conoce la huella para exigirla después.
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/core/network/p256.dart';
import 'package:frecu/core/network/tls_identity.dart';

void main() {
  group('P256', () {
    test('2·G y (n − 1)·G coinciden con los vectores conocidos', () {
      final two = P256.multiply(BigInt.two);
      expect(
        two.x.toRadixString(16),
        '7cf27b188d034f7e8a52380304b51ac3c08969e277f21b35a60b48fc47669978',
      );
      expect(
        two.y.toRadixString(16),
        '7775510db8ed040293d9ac69f7430dbba7dade63ce982299e04b79d227873d1',
      );
      final minusG = P256.multiply(P256.n - BigInt.one);
      expect(minusG.x, P256.g.x);
      expect(minusG.y, P256.p - P256.g.y);
      expect(P256.multiply(P256.n).isInfinity, isTrue);
    });

    test('k·G está en la curva y la firma ECDSA se verifica', () {
      final d = P256.randomScalar();
      final q = P256.multiply(d);
      expect(P256.isOnCurve(q), isTrue);
      final digest = sha256.convert(utf8.encode('frecu')).bytes;
      final signature = P256.sign(digest, d);
      expect(P256.verify(digest, signature, q), isTrue);
      final other = sha256.convert(utf8.encode('otra')).bytes;
      expect(P256.verify(other, signature, q), isFalse);
    });
  });

  group('TlsIdentity', () {
    test('cada identidad es nueva, con huella de 43 caracteres', () async {
      final watch = Stopwatch()..start();
      final a = await TlsIdentity.generate();
      final b = await TlsIdentity.generate();
      watch.stop();
      expect(a.pin, isNot(b.pin));
      expect(TlsPin.isValid(a.pin), isTrue);
      expect(a.pin, TlsPin.of(a.certificateDer));
      // Margen amplio para máquinas lentas: en un Mac tarda decenas de ms.
      expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
    });

    late HttpServer server;
    late TlsIdentity identity;

    setUp(() async {
      identity = await TlsIdentity.generate();
      server =
          await HttpServer.bindSecure(
              InternetAddress.loopbackIPv4,
              0,
              identity.serverContext(),
            )
            ..listen((request) async {
              request.response.write('ok');
              await request.response.close();
            });
    });

    tearDown(() => server.close(force: true));

    Future<String> get(HttpClient client) async {
      try {
        final request = await client.getUrl(
          Uri.parse('https://127.0.0.1:${server.port}/'),
        );
        final response = await request.close();
        return await response.transform(utf8.decoder).join();
      } finally {
        client.close(force: true);
      }
    }

    test('con la huella del certificado, conecta', () async {
      expect(await get(TlsPin.client(pin: identity.pin)), 'ok');
    });

    test('con otra huella, no conecta', () async {
      final other = await TlsIdentity.generate();
      await expectLater(
        get(TlsPin.client(pin: other.pin)),
        throwsA(isA<HandshakeException>()),
      );
    });

    test('sin huella (TOFU) conecta y cuenta la huella que vio', () async {
      String? seen;
      expect(await get(TlsPin.client(onSeen: (pin) => seen = pin)), 'ok');
      expect(seen, identity.pin);
    });

    test('un cliente sin TLS no habla con el servidor', () async {
      final client = HttpClient();
      addTearDown(() => client.close(force: true));
      await expectLater(() async {
        final request = await client.getUrl(
          Uri.parse('http://127.0.0.1:${server.port}/'),
        );
        await request.close();
      }(), throwsA(anything));
    });
  });
}
