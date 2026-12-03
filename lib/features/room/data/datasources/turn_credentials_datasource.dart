import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:frecu/core/constants/cloud_config.dart';
import 'package:frecu/core/logging/app_logger.dart';
import 'package:frecu/features/room/domain/entities/ice_server.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Pide al punto de encuentro los servidores STUN y TURN de una frecu por
/// internet. Si no responden, la voz queda con el STUN público: conecta
/// directo cuando el NAT lo deja, sin relé.
class TurnCredentialsDataSource {
  /// Crea la fuente con el [config] del modo internet.
  TurnCredentialsDataSource({
    this.config = CloudConfig.fromEnvironment,
    this.timeout = const Duration(seconds: 5),
    HttpClient Function()? httpClientFactory,
    String? appVersion,
    Future<String> Function()? appVersionLoader,
  }) : _httpClientFactory = httpClientFactory ?? HttpClient.new,
       _appVersion = _normalizeVersion(appVersion),
       _appVersionLoader = appVersionLoader ?? _loadPlatformVersion;

  /// Tamaño máximo permitido para el cuerpo de respuesta HTTP (64 KB).
  static const int maxResponseBytes = 64 * 1024;

  /// Cabecera HTTP con la versión instalada de la app.
  static const String appVersionHeader = 'X-Frecu-App-Version';

  /// Versión de respaldo cuando no se puede consultar el paquete instalado.
  static const String fallbackAppVersion = '1.0.0';

  /// Punto de encuentro.
  final CloudConfig config;

  /// Espera máxima de la respuesta.
  final Duration timeout;

  final HttpClient Function() _httpClientFactory;
  final String? _appVersion;
  final Future<String> Function() _appVersionLoader;
  Future<String>? _appVersionFuture;

  /// Servidores para la frecu [internetId]; nunca falla.
  Future<List<IceServer>> fetch(String internetId) async {
    if (!config.isEnabled) return const [IceServer.cloudflareStun];
    final version = await _resolveAppVersion();
    final client = _httpClientFactory();
    try {
      final request = await client
          .postUrl(config.turnCredentials(internetId))
          .timeout(timeout);
      request.headers.set(
        appVersionHeader,
        version,
        preserveHeaderCase: true,
      );
      final response = await request.close().timeout(timeout);
      if (response.statusCode != HttpStatus.ok) {
        AppLogger.w('TURN credentials refused: ${response.statusCode}');
        return const [IceServer.cloudflareStun];
      }
      final body = await _readBody(response).timeout(timeout);
      if (body == null) {
        AppLogger.w(
          'TURN credentials response exceeded $maxResponseBytes bytes',
        );
        return const [IceServer.cloudflareStun];
      }
      final servers = parse(body);
      return servers.isEmpty ? const [IceServer.cloudflareStun] : servers;
    } on Object catch (e) {
      AppLogger.w('Could not fetch TURN credentials: $e');
      return const [IceServer.cloudflareStun];
    } finally {
      client.close(force: true);
    }
  }

  Future<String> _resolveAppVersion() =>
      _appVersionFuture ??= _loadAppVersion();

  Future<String> _loadAppVersion() async {
    if (_appVersion != null) return _appVersion;
    try {
      final loaded = _normalizeVersion(await _appVersionLoader());
      return loaded ?? fallbackAppVersion;
    } on Object {
      return fallbackAppVersion;
    }
  }

  static Future<String> _loadPlatformVersion() async =>
      (await PackageInfo.fromPlatform()).version;

  static String? _normalizeVersion(String? raw) {
    final trimmed = raw?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }

  static Future<String?> _readBody(HttpClientResponse response) async {
    if (response.contentLength > maxResponseBytes) return null;
    final builder = BytesBuilder(copy: false);
    await for (final chunk in response) {
      if (builder.length + chunk.length > maxResponseBytes) return null;
      builder.add(chunk);
    }
    return utf8.decode(builder.takeBytes());
  }

  /// Lee `{"iceServers":[{urls, username?, credential?}]}`; `urls` puede
  /// ser un texto o una lista. Lo que no se entiende se descarta.
  static List<IceServer> parse(String body) {
    try {
      final json = jsonDecode(body);
      if (json is! Map<String, dynamic>) return const [];
      final raw = json['iceServers'];
      final entries = raw is List ? raw : [raw];
      return [
        for (final entry in entries)
          if (entry is Map<String, dynamic>)
            if (_urls(entry['urls']) case final urls when urls.isNotEmpty)
              IceServer(
                urls: urls,
                username: entry['username'] as String?,
                credential: entry['credential'] as String?,
              ),
      ];
    } on Object {
      return const [];
    }
  }

  static List<String> _urls(Object? value) => switch (value) {
    final String url => [url],
    final List<dynamic> urls => [
      for (final url in urls)
        if (url is String) url,
    ],
    _ => const [],
  };
}
