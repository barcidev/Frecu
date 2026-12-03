// AC4: CUANDO el permiso ya está concedido (también limitado o provisional), o está negado para siempre o restringido, ENTONCES no se pide; CUANDO se pide ENTONCES el resultado distingue concedido de negado (negado para siempre cuenta como negado), y un fallo al consultar o pedir no deja la frecu en mal estado.
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/core/error/failure.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/core/usecase/usecase.dart';
import 'package:frecu/features/permissions/domain/entities/app_permission.dart';
import 'package:frecu/features/permissions/domain/repositories/permission_repository.dart';
import 'package:frecu/features/room/domain/usecases/ask_room_notifications.dart';

/// Permisos con el estado que la prueba decide; anota lo que se consulta y
/// lo que se pide.
class _FakePermissions implements PermissionRepository {
  _FakePermissions({required this.status, this.answer});

  Result<AppPermissionStatus> status;
  Result<AppPermissionStatus>? answer;
  final List<AppPermission> checked = [];
  final List<AppPermission> requested = [];

  @override
  Future<Result<AppPermissionStatus>> checkStatus(
    AppPermission permission,
  ) async {
    checked.add(permission);
    return status;
  }

  @override
  Future<Result<AppPermissionStatus>> request(AppPermission permission) async {
    requested.add(permission);
    return answer ?? const Result.success(AppPermissionStatus.denied);
  }

  @override
  Future<Result<Map<AppPermission, AppPermissionStatus>>> requestAll(
    List<AppPermission> permissions,
  ) => throw UnimplementedError();

  @override
  Future<bool> openAppSettings() => throw UnimplementedError();
}

Result<AppPermissionStatus> _is(AppPermissionStatus status) =>
    Result.success(status);

const _broken = Result<AppPermissionStatus>.failure(
  Failure.unexpected(message: 'sin plugin'),
);

void main() {
  group('AskRoomNotifications', () {
    test('AC4: ya concedido (también limitado o provisional), no se '
        'pide', () async {
      for (final status in [
        AppPermissionStatus.granted,
        AppPermissionStatus.limited,
        AppPermissionStatus.provisional,
      ]) {
        final permissions = _FakePermissions(status: _is(status));

        final result = await AskRoomNotifications(permissions)(
          const NoParams(),
        );

        expect(result.dataOrNull, RoomNotificationsAsk.alreadyGranted);
        expect(permissions.checked, [AppPermission.notification]);
        expect(permissions.requested, isEmpty);
      }
    });

    test('AC4: negado para siempre o restringido, no se insiste', () async {
      for (final status in [
        AppPermissionStatus.permanentlyDenied,
        AppPermissionStatus.restricted,
      ]) {
        final permissions = _FakePermissions(status: _is(status));

        final result = await AskRoomNotifications(permissions)(
          const NoParams(),
        );

        expect(result.dataOrNull, RoomNotificationsAsk.denied);
        expect(permissions.requested, isEmpty);
      }
    });

    test('AC4: si falta, lo pide y dice si la persona lo concedió', () async {
      final permissions = _FakePermissions(
        status: _is(AppPermissionStatus.denied),
        answer: _is(AppPermissionStatus.granted),
      );

      final result = await AskRoomNotifications(permissions)(const NoParams());

      expect(result.dataOrNull, RoomNotificationsAsk.granted);
      expect(permissions.requested, [AppPermission.notification]);
    });

    test('AC4: si falta y lo niega (también para siempre), queda '
        'negado', () async {
      for (final status in [
        AppPermissionStatus.denied,
        AppPermissionStatus.permanentlyDenied,
        AppPermissionStatus.restricted,
      ]) {
        final permissions = _FakePermissions(
          status: _is(AppPermissionStatus.denied),
          answer: _is(status),
        );

        final result = await AskRoomNotifications(permissions)(
          const NoParams(),
        );

        expect(result.dataOrNull, RoomNotificationsAsk.denied);
        expect(permissions.requested, [AppPermission.notification]);
      }
    });

    test('AC4: un fallo al consultar o al pedir se devuelve como '
        'fallo', () async {
      final unreadable = _FakePermissions(status: _broken);
      final unaskable = _FakePermissions(
        status: _is(AppPermissionStatus.denied),
        answer: _broken,
      );

      final notRead = await AskRoomNotifications(unreadable)(const NoParams());
      final notAsked = await AskRoomNotifications(unaskable)(const NoParams());

      expect(notRead.isFailure, isTrue);
      expect(unreadable.requested, isEmpty);
      expect(notAsked.isFailure, isTrue);
    });
  });
}
