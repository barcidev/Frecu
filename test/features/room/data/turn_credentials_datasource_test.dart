import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/core/constants/cloud_config.dart';
import 'package:frecu/features/room/data/datasources/turn_credentials_datasource.dart';
import 'package:frecu/features/room/domain/entities/ice_server.dart';

void main() {
  late HttpServer server;
  late CloudConfig config;
  String? capturedVersionHeader;
  Future<void> Function(HttpRequest request)? handler;

  setUp(() async {
    capturedVersionHeader = null;
    server = (await HttpServer.bind(InternetAddress.loopbackIPv4, 0))
      ..listen((request) async {
        capturedVersionHeader = request.headers.value(
          TurnCredentialsDataSource.appVersionHeader,
        );
        await handler?.call(request);
      });
    config = CloudConfig('http://127.0.0.1:${server.port}');
  });

  tearDown(() async => server.close(force: true));

  test('AC1: rechaza respuestas con Content-Length > 64 KB o flujo chunked '
      '> 64 KB devolviendo STUN por defecto', () async {
    final ds = TurnCredentialsDataSource(config: config, appVersion: '1.2.3');

    handler = (request) async {
      final body = utf8.encode('{"iceServers":[]}${' ' * 70000}');
      request.response
        ..statusCode = HttpStatus.ok
        ..contentLength = body.length
        ..add(body);
      await request.response.close();
    };
    expect(
      await ds.fetch('0123456789abcdef0123456789abcdef'),
      const [IceServer.cloudflareStun],
    );

    handler = (request) async {
      request.response
        ..statusCode = HttpStatus.ok
        ..headers.chunkedTransferEncoding = true;
      for (var i = 0; i < 10; i++) {
        request.response.add(List<int>.filled(8192, 0x20));
      }
      await request.response.close();
    };
    expect(
      await ds.fetch('0123456789abcdef0123456789abcdef'),
      const [IceServer.cloudflareStun],
    );
  });

  test('AC1 y AC2: envía X-Frecu-App-Version cacheada (con respaldo 1.0.0), '
      'parsea respuestas <= 64 KB y maneja 426', () async {
    var loads = 0;
    final ds = TurnCredentialsDataSource(
      config: config,
      appVersionLoader: () async {
        loads++;
        return '1.4.0';
      },
    );

    handler = (request) async {
      request.response
        ..statusCode = HttpStatus.ok
        ..write(
          jsonEncode({
            'iceServers': [
              {
                'urls': ['turn:turn.example:3478'],
                'username': 'u1',
                'credential': 'p1',
              },
            ],
          }),
        );
      await request.response.close();
    };
    final servers = await ds.fetch('0123456789abcdef0123456789abcdef');
    expect(servers.single.username, 'u1');
    expect(capturedVersionHeader, '1.4.0');

    handler = (request) async {
      request.response.statusCode = HttpStatus.upgradeRequired;
      await request.response.close();
    };
    expect(
      await ds.fetch('0123456789abcdef0123456789abcdef'),
      const [IceServer.cloudflareStun],
    );
    expect(loads, 1);

    final fallback = TurnCredentialsDataSource(
      config: config,
      appVersionLoader: () async => throw StateError('no platform'),
    );
    await fallback.fetch('0123456789abcdef0123456789abcdef');
    expect(capturedVersionHeader, TurnCredentialsDataSource.fallbackAppVersion);
  });
}
