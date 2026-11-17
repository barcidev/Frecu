// AC2: CUANDO recibe el enlace corto `https://<host>/<alias>#<código>` (también con `#c=<código>`, con `#<código>&…` o con el alias en minúsculas) ENTONCES `InviteAliasDataSource` pide `GET /a/<ALIAS>` al punto de encuentro, sin el código en la ruta ni en la consulta. El caso de uso devuelve la invitación con el id que da el Worker (`r` y `x`), su nombre y su nota, y el código del fragmento.
// AC3: CUANDO el punto de encuentro responde `404` o algo que no es una frecu (JSON inválido o sin `room` de 32 hex) ENTONCES falla con `Failure.hostUnreachable()`. CUANDO no hay conexión, responde otro estado, no responde en el tiempo de espera (5 s) o la app no tiene punto de encuentro ENTONCES falla con `Failure.network()`.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/core/constants/cloud_config.dart';
import 'package:frecu/core/error/failure.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/lobby/data/datasources/invite_alias_datasource.dart';
import 'package:frecu/features/room/domain/entities/room_invite.dart';

/// Punto de encuentro falso: responde cada petición con [status] y [body]
/// (o no responde si [silent]) y guarda lo que se le pidió.
class _Cloud {
  HttpServer? _server;
  final List<Uri> requests = [];
  int status = HttpStatus.ok;
  String body = '';
  bool silent = false;

  CloudConfig get config => CloudConfig('http://127.0.0.1:${_server!.port}');

  Future<void> start() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server = server;
    server.listen((request) async {
      requests.add(request.uri);
      if (silent) return;
      request.response
        ..statusCode = status
        ..headers.contentType = ContentType.json
        ..write(body);
      await request.response.close();
    });
  }

  Future<void> stop() async => _server?.close(force: true);
}

/// Resuelve el alias `7KQ2X9` con el código `4827` en el punto de
/// encuentro [config].
Future<Result<RoomInvite>> _lookUp(
  CloudConfig config, {
  Duration timeout = const Duration(seconds: 5),
}) => InviteAliasDataSource(
  config: config,
  timeout: timeout,
).resolve(alias: '7KQ2X9', accessCode: '4827');

void main() {
  const id = '0123456789abcdef0123456789abcdef';
  late _Cloud cloud;

  setUp(() async {
    cloud = _Cloud();
    await cloud.start();
  });

  tearDown(() async => cloud.stop());

  test('AC2: asks /a/<alias> without the code and builds the invite', () async {
    cloud.body = jsonEncode({
      'room': id,
      'name': ' Ruta del domingo ',
      'n': 16,
    });

    final invite = (await _lookUp(cloud.config)).dataOrNull;

    expect(invite, isNotNull);
    expect(invite!.roomId, id);
    expect(invite.internetId, id);
    expect(invite.host, isEmpty);
    expect(invite.port, 0);
    expect(invite.accessCode, '4827');
    expect(invite.name, 'Ruta del domingo');
    expect(invite.note?.semitone, 16);
    expect(cloud.requests.single.path, '/a/7KQ2X9');
    expect(cloud.requests.single.toString(), isNot(contains('4827')));
  });

  test('AC2: a blank name or an invalid note are left out', () async {
    cloud.body = jsonEncode({'room': id, 'name': '  ', 'n': 99});

    final invite = (await _lookUp(cloud.config)).dataOrNull;

    expect(invite?.roomId, id);
    expect(invite?.name, isNull);
    expect(invite?.note, isNull);
  });

  test('AC3: an alias that is off the air is hostUnreachable', () async {
    cloud
      ..status = HttpStatus.notFound
      ..body = 'off the air';

    final result = await _lookUp(cloud.config);

    expect(result.failureOrNull, const Failure.hostUnreachable());
  });

  test('AC3: an answer that is not a room is hostUnreachable', () async {
    for (final body in ['not json', '[]', '{"room":"nope"}', '{"name":"x"}']) {
      cloud.body = body;

      final result = await _lookUp(cloud.config);

      expect(
        result.failureOrNull,
        const Failure.hostUnreachable(),
        reason: body,
      );
    }
  });

  test('AC3: another status is a network failure', () async {
    cloud.status = HttpStatus.internalServerError;

    final result = await _lookUp(cloud.config);

    expect(result.failureOrNull, const Failure.network());
  });

  test('AC3: no answer in time is a network failure', () async {
    cloud.silent = true;

    final result = await _lookUp(
      cloud.config,
      timeout: const Duration(milliseconds: 300),
    );

    expect(result.failureOrNull, const Failure.network());
  });

  test('AC3: no server is a network failure', () async {
    final closed = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final port = closed.port;
    await closed.close(force: true);

    final result = await _lookUp(CloudConfig('http://127.0.0.1:$port'));

    expect(result.failureOrNull, const Failure.network());
  });

  test('AC3: without a meeting point it fails without asking', () async {
    final result = await _lookUp(CloudConfig.disabled);

    expect(result.failureOrNull, const Failure.network());
    expect(cloud.requests, isEmpty);
  });
}
