import 'package:frecu/core/constants/cloud_config.dart';
import 'package:frecu/core/error/failure.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/core/usecase/usecase.dart';
import 'package:frecu/features/lobby/domain/repositories/invite_alias_lookup.dart';
import 'package:frecu/features/room/domain/entities/room_invite.dart';
import 'package:frecu/features/room/domain/entities/room_note.dart';
import 'package:frecu/features/room/domain/usecases/build_invite_qr.dart';

/// Caso de uso que convierte el enlace que abrió la app en la invitación
/// `frecu://join?…` que lee la tarjeta «Frecu encontrada».
///
/// - `frecu://…` pasa tal cual.
/// - El largo `https://<host>/j/<id>#c=…&n=…&name=…` se lee sin red.
/// - El corto `https://<host>/<alias>#<código>` (o `#c=<código>`) pide el
///   id, el nombre y la nota del alias a [InviteAliasLookup]; el código no
///   sale del teléfono.
///
/// Sin código, con un id o un alias inválidos o con otra ruta, falla con
/// `Failure.invalidAccessCode()`. Los fallos del alias pasan tal cual.
final class ResolveInviteLink implements UseCase<String, Uri> {
  /// Crea el caso de uso con quien resuelve los alias.
  const ResolveInviteLink(this._lookup);

  final InviteAliasLookup _lookup;

  static const _build = BuildInviteQr();

  static const _invalid = Result<String>.failure(Failure.invalidAccessCode());

  @override
  String get name => 'ResolveInviteLink';

  @override
  Future<Result<String>> call(Uri params) async {
    final scheme = params.scheme.toLowerCase();
    if (scheme == 'frecu') return Result.success(params.toString());
    if (scheme != 'http' && scheme != 'https') return _invalid;
    final segments = [
      for (final segment in params.pathSegments)
        if (segment.isNotEmpty) segment,
    ];
    if (segments case ['j', final id]) {
      return _long(id.toLowerCase(), params.fragment);
    }
    if (segments case [final alias]) {
      return _short(alias.toUpperCase(), params.fragment);
    }
    return _invalid;
  }

  /// El enlace largo: id de la ruta y código, nota y nombre del fragmento.
  Result<String> _long(String id, String fragment) {
    final values = _query(fragment);
    final code = values?['c']?.trim() ?? '';
    if (!CloudConfig.isRoomId(id) || code.isEmpty) return _invalid;
    final name = values?['name']?.trim() ?? '';
    final invite = RoomInvite(
      host: '',
      port: 0,
      roomId: id,
      accessCode: code,
      note: RoomNote.tryFromSemitone(int.tryParse(values?['n'] ?? '')),
      name: name.isEmpty ? null : name,
      internetId: id,
    );
    return Result.success(_build.buildUri(invite));
  }

  /// El enlace corto: pide al punto de encuentro la frecu del [alias].
  Future<Result<String>> _short(String alias, String fragment) async {
    final code = _shortCode(fragment);
    if (!CloudConfig.isAlias(alias) || code.isEmpty) return _invalid;
    final resolved = await _lookup.resolve(alias: alias, accessCode: code);
    return switch (resolved) {
      Success(:final data) => Result.success(_build.buildUri(data)),
      FailureResult(:final failure) => Result.failure(failure),
    };
  }

  /// El código del enlace corto: lo que va antes del primer `&` si son
  /// solo dígitos (`#4827`, `#4827&relay=1`) o, si no, el valor de `c=`.
  static String _shortCode(String fragment) {
    final lead = fragment.split('&').first;
    if (RegExp(r'^\d+$').hasMatch(lead)) return lead;
    return _query(fragment)?['c']?.trim() ?? '';
  }

  /// El fragmento leído como consulta (`c=…&n=…`); nulo si está mal
  /// codificado.
  static Map<String, String>? _query(String fragment) {
    try {
      return Uri.splitQueryString(fragment);
    } on Object {
      return null;
    }
  }
}
