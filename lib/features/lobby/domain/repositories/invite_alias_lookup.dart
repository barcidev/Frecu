import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/room/domain/entities/room_invite.dart';

/// Contrato para resolver el alias de un enlace corto
/// (`join.frecu.app/7KQ2X9#4827`) en la invitación a su frecu por internet.
abstract interface class InviteAliasLookup {
  /// Si hay punto de encuentro al que preguntar. Sin él, [resolve] falla
  /// con `Failure.network()` sin pedir nada.
  bool get isAvailable;

  /// La invitación a la frecu que tiene hoy el [alias] (en mayúsculas y
  /// válido), con el [accessCode] del enlace, que nunca sale del teléfono.
  ///
  /// Un alias libre o una respuesta que no es una frecu dan
  /// `Failure.hostUnreachable()`. Si el punto de encuentro exige actualizar
  /// la app (`426`), da `Failure.versionMismatch()`. Sin conexión, con otro
  /// estado, con un cuerpo mayor a 64 KB, sin respuesta a tiempo o sin punto
  /// de encuentro, `Failure.network()`.
  Future<Result<RoomInvite>> resolve({
    required String alias,
    required String accessCode,
  });
}
