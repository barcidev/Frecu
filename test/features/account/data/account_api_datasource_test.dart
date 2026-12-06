import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/core/constants/cloud_config.dart';
import 'package:frecu/core/error/failure.dart';
import 'package:frecu/features/account/data/datasources/account_api_datasource.dart';
import 'package:frecu/features/account/data/datasources/account_json.dart';
import 'package:frecu/features/account/domain/entities/account.dart';
import 'package:frecu/features/account/domain/entities/auth_provider.dart';
import 'package:frecu/features/pro/domain/entities/pro_plan.dart';
import 'package:frecu/features/pro/domain/entities/store_purchase.dart';

/// Lo que recibió el servidor de prueba.
class _Seen {
  _Seen(this.method, this.path, this.session, this.body);
  final String method;
  final String path;
  final String? session;
  final Object? body;
}

const _accountJson = {
  'id': 'acc_1',
  'provider': 'apple',
  'email': 'x7k2@privaterelay.appleid.com',
  'name': 'Jorge Palacio',
  'pro': {
    'plan': 'annual',
    'store': 'app_store',
    'expiresAt': '2027-12-03T15:04:05Z',
    'active': true,
  },
};

void main() {
  late HttpServer server;
  late List<_Seen> seen;
  late int status;
  late Object? reply;

  setUp(() async {
    seen = [];
    status = 200;
    reply = {'session': 's-1', 'account': _accountJson};
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0)
      ..listen((request) async {
        final text = await utf8.decodeStream(request);
        seen.add(
          _Seen(
            request.method,
            request.uri.path,
            request.headers.value(CloudConfig.sessionHeader),
            text.isEmpty ? null : jsonDecode(text),
          ),
        );
        request.response.statusCode = status;
        if (reply != null) {
          request.response.headers.contentType = ContentType.json;
          request.response.write(jsonEncode(reply));
        }
        await request.response.close();
      });
  });

  tearDown(() => server.close(force: true));

  AccountApiDataSource api() => AccountApiDataSource(
    config: CloudConfig('http://127.0.0.1:${server.port}'),
    appVersionLoader: () async => '1.0.0',
  );

  test('entrar con Google manda el token y lee sesión y cuenta', () async {
    final result = await api().signInGoogle('google-token');
    final data = result.dataOrNull!;
    expect(data.session, 's-1');
    expect(data.account.provider, AuthProvider.apple);
    expect(data.account.pro?.plan, ProPlan.annual);
    expect(data.account.pro?.store, ProStore.appStore);
    expect(seen.single.method, 'POST');
    expect(seen.single.path, '/auth/google');
    expect(seen.single.body, {'idToken': 'google-token'});
  });

  test('entrar con Apple omite los nombres que no llegaron', () async {
    await api().signInApple(identityToken: 'id', authorizationCode: 'code');
    expect(seen.single.path, '/auth/apple');
    expect(seen.single.body, {
      'identityToken': 'id',
      'authorizationCode': 'code',
    });
  });

  test('leer la cuenta manda la sesión en X-Frecu-Session', () async {
    reply = {'account': _accountJson};
    final result = await api().fetch('s-1');
    expect(result.dataOrNull?.account.id, 'acc_1');
    expect(result.dataOrNull?.session, isNull);
    expect(seen.single.method, 'GET');
    expect(seen.single.session, 's-1');
  });

  test('leer la cuenta entrega la sesión renovada', () async {
    reply = {'session': 's-2', 'account': _accountJson};
    final result = await api().fetch('s-1');
    expect(result.dataOrNull?.account.id, 'acc_1');
    expect(result.dataOrNull?.session, 's-2');
  });

  test('vincular una compra de Play manda el token de compra', () async {
    reply = {'account': _accountJson};
    await api().link(
      's-1',
      const StorePurchase.play(
        productId: 'frecu_pro_monthly',
        purchaseToken: 'tok',
      ),
    );
    expect(seen.single.path, '/pro/link');
    expect(seen.single.body, {
      'platform': 'android',
      'productId': 'frecu_pro_monthly',
      'purchaseToken': 'tok',
    });
  });

  test('vincular una compra del App Store manda la transacción', () async {
    reply = {'account': _accountJson};
    await api().link(
      's-1',
      const StorePurchase.appStore(
        productId: 'frecu_pro_annual',
        transactionId: '2000',
      ),
    );
    expect(seen.single.body, {
      'platform': 'ios',
      'productId': 'frecu_pro_annual',
      'transactionId': '2000',
    });
  });

  test('409 taken trae el correo enmascarado', () async {
    status = 409;
    reply = {'error': 'taken', 'hint': 'j•••@icloud.com'};
    final result = await api().link(
      's-1',
      const StorePurchase.play(
        productId: 'frecu_pro_annual',
        purchaseToken: 't',
      ),
    );
    expect(
      result.failureOrNull,
      const Failure.account(
        AccountFailureReason.taken,
        hint: 'j•••@icloud.com',
      ),
    );
  });

  test('401 sin cuerpo es sesión inválida', () async {
    status = 401;
    reply = null;
    final result = await api().fetch('s-1');
    expect(
      result.failureOrNull,
      const Failure.account(AccountFailureReason.noSession),
    );
  });

  test('el servidor caído o saturado no es «sin internet»', () async {
    for (final (code, body) in [
      (502, {'error': 'store_unavailable'}),
      (429, {'error': 'rate_limited'}),
      (503, null),
    ]) {
      status = code;
      reply = body;
      final result = await api().fetch('s-1');
      expect(
        result.failureOrNull,
        const Failure.account(AccountFailureReason.unavailable),
        reason: '$code',
      );
    }
  });

  test('borrar responde éxito con 204', () async {
    status = 204;
    reply = null;
    final result = await api().delete('s-1');
    expect(result.isSuccess, isTrue);
    expect(seen.single.method, 'DELETE');
  });

  test('una respuesta sin cuenta es un fallo', () async {
    reply = {'session': 's-1'};
    final result = await api().signInGoogle('t');
    expect(
      result.failureOrNull,
      const Failure.account(AccountFailureReason.failed),
    );
  });

  test('sin servidor responde de red', () async {
    final port = server.port;
    await server.close(force: true);
    final result = await AccountApiDataSource(
      config: CloudConfig('http://127.0.0.1:$port'),
      appVersionLoader: () async => '1.0.0',
    ).fetch('s');
    expect(
      result.failureOrNull,
      const Failure.account(AccountFailureReason.network),
    );
  });

  test('sin punto de encuentro no está configurado', () async {
    // Sin FRECU_CLOUD_URL (como en las pruebas) no hay punto de encuentro.
    final result = await AccountApiDataSource().fetch('s');
    expect(
      result.failureOrNull,
      const Failure.account(AccountFailureReason.notConfigured),
    );
  });

  test('C4: entrar manda el nonce en claro a Google y Apple', () async {
    await api().signInGoogle('g', nonce: 'n1');
    await api().signInApple(
      identityToken: 'id',
      authorizationCode: 'code',
      nonce: 'n2',
    );
    expect(seen[0].body, {'idToken': 'g', 'nonce': 'n1'});
    expect(seen[1].body, {
      'identityToken': 'id',
      'authorizationCode': 'code',
      'nonce': 'n2',
    });
  });

  group('AccountJson', () {
    test('C2: lee y guarda el token de compras de la cuenta (UUID)', () {
      final account = AccountJson.parse({
        ..._accountJson,
        'storeAccountToken': '1E3D7923-44A5-53CA-969E-DA2F29FFFEC7',
      })!;
      expect(account.storeToken, '1e3d7923-44a5-53ca-969e-da2f29fffec7');
      expect(AccountJson.parse(AccountJson.encode(account)), account);
      expect(
        AccountJson.parse({..._accountJson, 'storeAccountToken': 'no-es-uuid'})!
            .storeToken,
        isNull,
      );
      expect(AccountJson.parse(_accountJson)!.storeToken, isNull);
    });

    test('ida y vuelta conserva la cuenta', () {
      final account = AccountJson.parse(_accountJson)!;
      expect(AccountJson.parse(AccountJson.encode(account)), account);
      expect(account.firstName, 'Jorge');
      expect(account.hasProAt(DateTime.utc(2027)), isTrue);
      expect(account.hasProAt(DateTime.utc(2028)), isFalse);
    });

    test('rechaza proveedores desconocidos y deja Pro ilegible en nulo', () {
      expect(AccountJson.parse({'id': 'a', 'provider': 'x'}), isNull);
      final account = AccountJson.parse({
        'id': 'a',
        'provider': 'google',
        'email': '  ',
        'pro': {'plan': 'weekly'},
      })!;
      expect(account.email, isNull);
      expect(account.pro, isNull);
      expect(account.firstName, isNull);
    });
  });
}
