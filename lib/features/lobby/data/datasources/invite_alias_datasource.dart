import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:frecu/core/constants/cloud_config.dart';
import 'package:frecu/core/error/failure.dart';
import 'package:frecu/core/logging/app_logger.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/lobby/domain/repositories/invite_alias_lookup.dart';
import 'package:frecu/features/room/domain/entities/room_invite.dart';
import 'package:frecu/features/room/domain/entities/room_note.dart';

/// Pide al punto de encuentro los datos públicos del alias de un enlace
/// corto (`GET /a/<alias>`: id, nombre y nota) y arma con ellos la
/// invitación por internet. El código del enlace nunca se manda.
class InviteAliasDataSource implements InviteAliasLookup {
  /// Crea la fuente con el [config] del modo internet.
  InviteAliasDataSource({
    this.config = CloudConfig.fromEnvironment,
    this.timeout = const Duration(seconds: 5),
    HttpClient Function()? httpClientFactory,
  }) : _httpClientFactory = httpClientFactory ?? HttpClient.new;

  /// Punto de encuentro.
  final CloudConfig config;

  /// Espera máxima de la conexión, la respuesta y su cuerpo.
  final Duration timeout;

  final HttpClient Function() _httpClientFactory;

  @override
  bool get isAvailable => config.isEnabled;

  @override
  Future<Result<RoomInvite>> resolve({
    required String alias,
    required String accessCode,
  }) async {
    if (!isAvailable) return const Result.failure(Failure.network());
    final client = _httpClientFactory();
    try {
      final request = await client
          .getUrl(config.aliasInfo(alias))
          .timeout(timeout);
      final response = await request.close().timeout(timeout);
      final body = await response
          .transform(utf8.decoder)
          .join()
          .timeout(timeout);
      if (response.statusCode == HttpStatus.notFound) {
        return const Result.failure(Failure.hostUnreachable());
      }
      if (response.statusCode != HttpStatus.ok) {
        AppLogger.w('Alias lookup refused: ${response.statusCode}');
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
