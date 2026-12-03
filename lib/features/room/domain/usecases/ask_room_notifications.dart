import 'package:frecu/core/result/result.dart';
import 'package:frecu/core/usecase/usecase.dart';
import 'package:frecu/features/permissions/domain/entities/app_permission.dart';
import 'package:frecu/features/permissions/domain/repositories/permission_repository.dart';

/// Qué pasó al pedir el permiso de notificaciones ([AskRoomNotifications]).
enum RoomNotificationsAsk {
  /// Ya estaba concedido (también limitado o provisional): no se pidió.
  alreadyGranted,

  /// Faltaba, se pidió y la persona lo concedió.
  granted,

  /// Sigue sin concederse: la persona lo negó, o estaba negado para siempre
  /// o restringido y no se pidió.
  denied,
}

/// Caso de uso para pedir el permiso de notificaciones, del que depende la
/// tarjeta de la frecu, solo si falta y el sistema aún puede pedirlo.
///
/// Negado para siempre o restringido no se pide: no se insiste. En Android
/// la consulta no distingue «negado para siempre» (dice negado): entonces se
/// pide y el sistema contesta sin mostrar nada.
final class AskRoomNotifications
    implements UseCase<RoomNotificationsAsk, NoParams> {
  /// Constructor con inyección del repositorio de permisos.
  const AskRoomNotifications(this._repository);

  final PermissionRepository _repository;

  @override
  String get name => 'AskRoomNotifications';

  @override
  Future<Result<RoomNotificationsAsk>> call(NoParams params) async {
    const permission = AppPermission.notification;
    switch (await _repository.checkStatus(permission)) {
      case FailureResult(:final failure):
        return Result.failure(failure);
      case Success(:final data) when _isGranted(data):
        return const Result.success(RoomNotificationsAsk.alreadyGranted);
      case Success(
        data: AppPermissionStatus.permanentlyDenied ||
            AppPermissionStatus.restricted,
      ):
        return const Result.success(RoomNotificationsAsk.denied);
      case Success():
        break;
    }
    return switch (await _repository.request(permission)) {
      FailureResult(:final failure) => Result.failure(failure),
      Success(:final data) => Result.success(
        _isGranted(data)
            ? RoomNotificationsAsk.granted
            : RoomNotificationsAsk.denied,
      ),
    };
  }

  static bool _isGranted(AppPermissionStatus status) => switch (status) {
    AppPermissionStatus.granted ||
    AppPermissionStatus.limited ||
    AppPermissionStatus.provisional => true,
    AppPermissionStatus.denied ||
    AppPermissionStatus.permanentlyDenied ||
    AppPermissionStatus.restricted => false,
  };
}
