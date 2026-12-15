import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:frecu/core/constants/cloud_config.dart';
import 'package:frecu/core/error/failure.dart';
import 'package:frecu/core/logging/app_logger.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/app_update/domain/entities/update_policy.dart';
import 'package:frecu/features/app_update/domain/repositories/update_policy_source.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Lee la configuración remota del punto de encuentro (`GET /config`,
/// tabla `app_config` de D1) y arma con ella la [UpdatePolicy].
class AppConfigDataSource implements UpdatePolicySource {
  /// Crea la fuente con el [config] del modo internet.
  AppConfigDataSource({
    this.config = CloudConfig.fromEnvironment,
    this.timeout = const Duration(seconds: 5),
    HttpClient Function()? httpClientFactory,
    Future<String> Function()? appVersionLoader,
  }) : _httpClientFactory = httpClientFactory ?? HttpClient.new,
       _appVersionLoader = appVersionLoader ?? _loadPlatformVersion;

  /// Tamaño máximo permitido para el cuerpo de respuesta HTTP (64 KB).
  static const int maxResponseBytes = 64 * 1024;

  /// Punto de encuentro.
  final CloudConfig config;

  /// Espera máxima de la conexión, la respuesta y su cuerpo.
  final Duration timeout;

  final HttpClient Function() _httpClientFactory;
  final Future<String> Function() _appVersionLoader;

  @override
  bool get isAvailable => config.isEnabled;

  @override
  Future<Result<UpdatePolicy>> fetch() async {
    if (!isAvailable) return const Result.failure(Failure.network());
    final client = _httpClientFactory();
    try {
      final request = await client.getUrl(config.appConfig).timeout(timeout);
      request.headers.set(
        CloudConfig.appVersionHeader,
        await _appVersion(),
        preserveHeaderCase: true,
      );
      final response = await request.close().timeout(timeout);
      if (response.statusCode == HttpStatus.upgradeRequired) {
        // La versión instalada ya no sirve: que la tienda la reemplace.
        unawaited(response.drain<void>().catchError((_) {}));
        return const Result.success(UpdatePolicy(forced: true));
      }
      if (response.statusCode != HttpStatus.ok) {
        unawaited(response.drain<void>().catchError((_) {}));
        AppLogger.w('App config refused: ${response.statusCode}');
        return const Result.failure(Failure.network());
      }
      final body = await _readBody(response).timeout(timeout);
      final policy = body == null ? null : parse(body);
      if (policy == null) {
        AppLogger.w('App config answered something unexpected');
        return const Result.failure(Failure.network());
      }
      return Result.success(policy);
    } on Object catch (e) {
      AppLogger.w('Could not read the app config: $e');
      return const Result.failure(Failure.network());
    } finally {
      client.close(force: true);
    }
  }

  Future<String> _appVersion() async {
    try {
      final version = (await _appVersionLoader()).trim();
      return version.isEmpty ? CloudConfig.fallbackAppVersion : version;
    } on Object {
      return CloudConfig.fallbackAppVersion;
    }
  }

  static Future<String> _loadPlatformVersion() async =>
      (await PackageInfo.fromPlatform()).version;

  static Future<String?> _readBody(HttpClientResponse response) async {
    if (response.contentLength > maxResponseBytes) return null;
    final builder = BytesBuilder(copy: false);
    var total = 0;
    await for (final chunk in response) {
      total += chunk.length;
      if (total > maxResponseBytes) return null;
      builder.add(chunk);
    }
    return utf8.decode(builder.takeBytes());
  }

  /// Lee `{"update_prompt_enabled": bool, "update_forced": bool}`. Una
  /// clave ausente o que no es booleana conserva su valor por defecto; nulo
  /// si no es un objeto JSON.
  static UpdatePolicy? parse(String body) {
    final Object? json;
    try {
      json = jsonDecode(body);
    } on FormatException {
      return null;
    }
    if (json is! Map<String, dynamic>) return null;
    const defaults = UpdatePolicy();
    return UpdatePolicy(
      promptEnabled: switch (json['update_prompt_enabled']) {
        final bool value => value,
        _ => defaults.promptEnabled,
      },
      forced: switch (json['update_forced']) {
        final bool value => value,
        _ => defaults.forced,
      },
    );
  }
}
