import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/core/constants/cloud_config.dart';
import 'package:frecu/core/error/failure.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/app_update/data/datasources/app_config_datasource.dart';
import 'package:frecu/features/app_update/domain/entities/update_policy.dart';

void main() {
  late HttpServer server;
  late int status;
  late String body;
  final paths = <String>[];
  final versions = <String?>[];

  setUp(() async {
    status = HttpStatus.ok;
    body = '';
    paths.clear();
    versions.clear();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0)
      ..listen((request) async {
        paths.add(request.uri.path);
        versions.add(request.headers.value(CloudConfig.appVersionHeader));
        request.response
          ..statusCode = status
          ..headers.contentType = ContentType.json
          ..write(body);
        await request.response.close();
      });
  });

  tearDown(() => server.close(force: true));

  AppConfigDataSource source() => AppConfigDataSource(
    config: CloudConfig('http://127.0.0.1:${server.port}'),
    appVersionLoader: () async => '1.0.1',
  );

  test('lee GET /config con la versión de la app', () async {
    body = '{"update_prompt_enabled":false,"update_forced":true}';
    final result = await source().fetch();
    expect(
      result,
      const Result<UpdatePolicy>.success(
        UpdatePolicy(promptEnabled: false, forced: true),
      ),
    );
    expect(paths, ['/config']);
    expect(versions, ['1.0.1']);
  });

  test('una clave ausente o no booleana conserva su valor por defecto', () {
    expect(
      AppConfigDataSource.parse('{"update_forced":"true"}'),
      const UpdatePolicy(),
    );
    expect(AppConfigDataSource.parse('[]'), isNull);
    expect(AppConfigDataSource.parse('no json'), isNull);
  });

  test('426 (versión ya no admitida) da una política forzada', () async {
    status = HttpStatus.upgradeRequired;
    expect(
      await source().fetch(),
      const Result<UpdatePolicy>.success(UpdatePolicy(forced: true)),
    );
  });

  test('otro estado o sin punto de encuentro: Failure.network()', () async {
    status = HttpStatus.internalServerError;
    expect(
      await source().fetch(),
      const Result<UpdatePolicy>.failure(Failure.network()),
    );
    final disabled = AppConfigDataSource();
    expect(disabled.isAvailable, isFalse);
    expect(
      await disabled.fetch(),
      const Result<UpdatePolicy>.failure(Failure.network()),
    );
  });
}
