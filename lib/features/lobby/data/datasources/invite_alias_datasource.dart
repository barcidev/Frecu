import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:frecu/core/constants/cloud_config.dart';
import 'package:frecu/core/error/failure.dart';
import 'package:frecu/core/logging/app_logger.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/lobby/domain/repositories/invite_alias_lookup.dart';
import 'package:frecu/features/room/domain/entities/room_invite.dart';
import 'package:frecu/features/room/domain/entities/room_note.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Pide al punto de encuentro los datos públicos del alias de un enlace
/// corto (`GET /a/<alias>`: id, nombre y nota) y arma con ellos la
/// invitación por internet. El código del enlace nunca se manda.
class InviteAliasDataSource implements InviteAliasLookup {
  /// Crea la fuente con el [config] del modo internet.
  InviteAliasDataSource({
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

  /// Espera máxima de la conexión, la respuesta y su cuerpo.
  final Duration timeout;

  final HttpClient Function() _httpClientFactory;
  final String? _appVersion;
  final Future<String> Function() _appVersionLoader;
  Future<String>? _appVersionFuture;

  @override
  bool get isAvailable => config.isEnabled;

  @override
  Future<Result<RoomInvite>> resolve({
    required String alias,
    required String accessCode,
  }) async {
    if (!isAvailable) return const Result.failure(Failure.network());
    final version = await _resolveAppVersion();
    final client = _httpClientFactory();
    try {
      final request = await client
          .getUrl(config.aliasInfo(alias))
          .timeout(timeout);
      request.headers.set(
        appVersionHeader,
        version,
        preserveHeaderCase: true,
      );
      final response = await request.close().timeout(timeout);
      final statusFailure = _failureForStatus(response.statusCode, version);
      if (statusFailure != null) return Result.failure(statusFailure);
      final body = await _readBody(response).timeout(timeout);
      if (body == null) {
        AppLogger.w('Alias lookup response exceeded $maxResponseBytes bytes');
        return const Result.failure(Failure.network());
      }
      final invite = parse(body, accessCode);
      if (invite == null) {
        AppLogger.w('Alias lookup answered something that is not a room');
        return const Result.failure(Failure.hostUnreachable());
      }
      return Result.success(invite);
    } on Object catch (e) {
      AppLogger.w('Could not look up the alias: $e');
      return const Result.failure(Failure.network());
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

  static String? _normalizeVersion(String? value) {
    final trimmed = value?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }

  static Failure? _failureForStatus(int statusCode, String version) {
    if (statusCode == HttpStatus.ok) return null;
    if (statusCode == HttpStatus.notFound) {
      return const Failure.hostUnreachable();
    }
    if (statusCode == HttpStatus.upgradeRequired) {
      AppLogger.w('Alias lookup requires app update ($version)');
      return const Failure.versionMismatch();
    }
    AppLogger.w('Alias lookup refused: $statusCode');
    return const Failure.network();
  }

  /// Lee el cuerpo de [response] hasta [maxResponseBytes] bytes. Devuelve
  /// `null` sin consumir el resto del flujo si `contentLength` o los bytes
  /// acumulados superan el límite.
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

  /// Lee `{"room":…,"name"?:…,"n"?:…}` y arma la invitación por internet
  /// con [accessCode]: sin dirección local, con el id de la frecu como sala
  /// e id por internet. Nulo si no es una frecu (sin `room` de 32 hex). Un
  /// nombre vacío o una nota inválida se omiten.
  static RoomInvite? parse(String body, String accessCode) {
    final Object? json;
    try {
      json = jsonDecode(body);
    } on FormatException {
      return null;
    }
    if (json is! Map<String, dynamic>) return null;
    final room = json['room'];
    if (room is! String || !CloudConfig.isRoomId(room)) return null;
    final name = json['name'];
    final trimmed = name is String ? name.trim() : '';
    final note = json['n'];
    return RoomInvite(
      host: '',
      port: 0,
      roomId: room,
      accessCode: accessCode,
      note: RoomNote.tryFromSemitone(note is int ? note : null),
      name: trimmed.isEmpty ? null : trimmed,
      internetId: room,
    );
  }
}
