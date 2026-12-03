// AC2: CUANDO recibe el enlace corto `https://<host>/<alias>#<código>` (también con `#c=<código>`, con `#<código>&…` o con el alias en minúsculas) ENTONCES `InviteAliasDataSource` pide `GET /a/<ALIAS>` al punto de encuentro, sin el código en la ruta ni en la consulta. El caso de uso devuelve la invitación con el id que da el Worker (`r` y `x`), su nombre y su nota, y el código del fragmento.
// AC3: CUANDO el punto de encuentro responde `404` o algo que no es una frecu (JSON inválido o sin `room` de 32 hex) ENTONCES falla con `Failure.hostUnreachable()`. CUANDO no hay conexión, responde otro estado, no responde en el tiempo de espera (5 s) o la app no tiene punto de encuentro ENTONCES falla con `Failure.network()`.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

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
  final List<String?> appVersions = [];
  int status = HttpStatus.ok;
  String body = '';
  bool silent = false;
  Future<void> Function(HttpRequest request)? handler;

  CloudConfig get config => CloudConfig('http://127.0.0.1:${_server!.port}');

  Future<void> start() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server = server;
    server.listen((request) async {
      requests.add(request.uri);
      appVersions.add(request.headers.value('X-Frecu-App-Version'));
      if (handler case final custom?) {
        await custom(request);
        return;
      }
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

class _SpyHeaders extends Fake implements HttpHeaders {
  final Map<String, Object> values = {};

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    values[name] = value;
  }
}

class _SpyRequest extends Fake implements HttpClientRequest {
  _SpyRequest(this._response);

  final HttpClientResponse _response;

  @override
  final _SpyHeaders headers = _SpyHeaders();

  @override
  Future<HttpClientResponse> close() async => _response;
}

class _SpyResponse extends Fake implements HttpClientResponse {
  _SpyResponse({
    required this.statusCode,
    required this.contentLength,
    Stream<List<int>>? stream,
  }) : _stream = stream ?? const Stream<List<int>>.empty();

  @override
  final int statusCode;

  @override
  final int contentLength;

  final Stream<List<int>> _stream;

  bool listened = false;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    listened = true;
    return _stream.listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }
}

class _SpyClient extends Fake implements HttpClient {
  _SpyClient(this.request);

  final _SpyRequest request;
  bool closedWithForce = false;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async => request;

  @override
  void close({bool force = false}) {
    closedWithForce = force;
  }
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

  group('PERF-002: 64 KB HTTP body cap', () {
    test('AC1: rejects Content-Length > 64 KB without waiting for body', () async {
      final hold = Completer<void>();
      addTearDown(() {
        if (!hold.isCompleted) hold.complete();
      });
      cloud.handler = (request) async {
        request.response
          ..statusCode = HttpStatus.ok
          ..bufferOutput = false
          ..contentLength = InviteAliasDataSource.maxResponseBytes + 1;
        try {
          request.response.add(const [0x7b]);
          await request.response.flush();
          await hold.future;
          await request.response.close();
        } on Object {
          // El cliente cerró el socket tras rechazar Content-Length.
        }
      };

      final watch = Stopwatch()..start();
      final result = await _lookUp(cloud.config);
      watch.stop();

      expect(result.failureOrNull, const Failure.network());
      expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
    });

    test(
      'AC1: does not subscribe to stream when Content-Length > 64 KB',
      () async {
        final response = _SpyResponse(
          statusCode: HttpStatus.ok,
          contentLength: InviteAliasDataSource.maxResponseBytes + 1,
        );
        final client = _SpyClient(_SpyRequest(response));
        final dataSource = InviteAliasDataSource(
          config: const CloudConfig('https://join.frecu.app'),
          httpClientFactory: () => client,
          appVersion: '1.0.0',
        );

        final result = await dataSource.resolve(
          alias: '7KQ2X9',
          accessCode: '4827',
        );

        expect(result.failureOrNull, const Failure.network());
        expect(response.listened, isFalse);
        expect(client.closedWithForce, isTrue);
      },
    );

    test(
      'AC2: aborts chunked response > 64 KB without waiting for stream end',
      () async {
        final hold = Completer<void>();
        addTearDown(() {
          if (!hold.isCompleted) hold.complete();
        });
        cloud.handler = (request) async {
          request.response
            ..statusCode = HttpStatus.ok
            ..bufferOutput = false;
          try {
            final chunk = Uint8List(8 * 1024)..fillRange(0, 8 * 1024, 0x20);
            for (var i = 0; i < 9; i++) {
              request.response.add(chunk);
              await request.response.flush();
            }
            await hold.future;
            await request.response.close();
          } on Object {
            // El cliente cerró el socket al superar 64 KB.
          }
        };

        final watch = Stopwatch()..start();
        final result = await _lookUp(cloud.config);
        watch.stop();

        expect(result.failureOrNull, const Failure.network());
        expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
      },
    );

    test(
      'AC2: cancels chunked stream on crossing 64 KB without reading the rest',
      () async {
        var delivered = 0;
        var cancelled = false;
        late StreamController<List<int>> controller;
        controller = StreamController<List<int>>(
          onListen: () async {
            for (var i = 0; i < 10 && !cancelled; i++) {
              delivered++;
              controller.add(Uint8List(16 * 1024));
              await Future<void>.delayed(Duration.zero);
            }
            if (!controller.isClosed) await controller.close();
          },
          onCancel: () {
            cancelled = true;
          },
        );
        final response = _SpyResponse(
          statusCode: HttpStatus.ok,
          contentLength: -1,
          stream: controller.stream,
        );
        final client = _SpyClient(_SpyRequest(response));
        final dataSource = InviteAliasDataSource(
          config: const CloudConfig('https://join.frecu.app'),
          httpClientFactory: () => client,
          appVersion: '1.0.0',
        );

        final result = await dataSource.resolve(
          alias: '7KQ2X9',
          accessCode: '4827',
        );

        expect(result.failureOrNull, const Failure.network());
        expect(response.listened, isTrue);
        expect(cancelled, isTrue);
        expect(delivered, 5);
        expect(client.closedWithForce, isTrue);
      },
    );

    test('AC2: accepts a valid JSON response of exactly 64 KB', () async {
      final base = jsonEncode({'room': id, 'name': 'Exacta'});
      final padding = InviteAliasDataSource.maxResponseBytes - base.length;
      cloud.body = '$base${' ' * padding}';
      expect(utf8.encode(cloud.body).length, InviteAliasDataSource.maxResponseBytes);

      final result = await _lookUp(cloud.config);

      expect(result.dataOrNull?.roomId, id);
      expect(result.dataOrNull?.name, 'Exacta');
    });
  });

  group('FUNC-003: X-Frecu-App-Version and 426 Upgrade Required', () {
    test('AC3: sends X-Frecu-App-Version with injected appVersion', () async {
      cloud.body = jsonEncode({'room': id});
      final dataSource = InviteAliasDataSource(
        config: cloud.config,
        appVersion: '2.4.1',
      );

      final result = await dataSource.resolve(
        alias: '7KQ2X9',
        accessCode: '4827',
      );

      expect(result.dataOrNull?.roomId, id);
      expect(cloud.appVersions, ['2.4.1']);
    });

    test(
      'AC3: loads appVersionLoader once and caches it across requests',
      () async {
        cloud.body = jsonEncode({'room': id});
        var loads = 0;
        final dataSource = InviteAliasDataSource(
          config: cloud.config,
          appVersionLoader: () async {
            loads++;
            return ' 1.3.0 ';
          },
        );

        await dataSource.resolve(alias: '7KQ2X9', accessCode: '4827');
        await dataSource.resolve(alias: '7KQ2X9', accessCode: '4827');

        expect(loads, 1);
        expect(cloud.appVersions, ['1.3.0', '1.3.0']);
      },
    );

    test(
      'AC3: falls back to 1.0.0 when platform lookup fails or returns blank',
      () async {
        cloud.body = jsonEncode({'room': id});

        await _lookUp(cloud.config);
        await InviteAliasDataSource(
          config: cloud.config,
          appVersionLoader: () async => throw StateError('no platform channel'),
        ).resolve(alias: '7KQ2X9', accessCode: '4827');
        await InviteAliasDataSource(
          config: cloud.config,
          appVersionLoader: () async => '   ',
        ).resolve(alias: '7KQ2X9', accessCode: '4827');

        expect(cloud.appVersions, ['1.0.0', '1.0.0', '1.0.0']);
      },
    );

    test(
      'AC4: handles 426 Upgrade Required cleanly as Failure.versionMismatch',
      () async {
        cloud
          ..status = HttpStatus.upgradeRequired
          ..body = jsonEncode({
            'error': 'upgrade_required',
            'minVersion': '2.0.0',
          });

        final result = await _lookUp(cloud.config);

        expect(result.failureOrNull, const Failure.versionMismatch());
      },
    );

    test('AC4: 426 response does not read the response body', () async {
      final response = _SpyResponse(
        statusCode: HttpStatus.upgradeRequired,
        contentLength: InviteAliasDataSource.maxResponseBytes + 100,
      );
      final client = _SpyClient(_SpyRequest(response));
      final dataSource = InviteAliasDataSource(
        config: const CloudConfig('https://join.frecu.app'),
        httpClientFactory: () => client,
        appVersion: '0.9.0',
      );

      final result = await dataSource.resolve(
        alias: '7KQ2X9',
        accessCode: '4827',
      );

      expect(result.failureOrNull, const Failure.versionMismatch());
      expect(response.listened, isFalse);
      expect(client.closedWithForce, isTrue);
    });
  });
}
