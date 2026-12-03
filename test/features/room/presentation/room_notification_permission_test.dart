// AC1: CUANDO se abre una frecu como anfitrión (`createRoom`) con tarjeta de la frecu (Android), el permiso de notificaciones negado y el sistema aún puede pedirlo ENTONCES `createRoom` devuelve la frecu sin esperar al permiso, y el permiso se pide una sola vez, después de que la voz termina de unirse (`joinMesh`, que pide el micrófono), no antes.
// AC2: CUANDO se entra como invitado (`joinRoom` por IP o QR, o `joinInternetRoom`) en las mismas condiciones ENTONCES el permiso se pide una sola vez, después de que la voz se une, y la entrada no espera la respuesta.
// AC3: CUANDO la persona concede el permiso ENTONCES la app pide a lo nativo volver a publicar la tarjeta (`refresh` por `frecu/room_service`) si el servicio corre; CUANDO lo niega ENTONCES la frecu sigue activa y no se vuelve a publicar nada.
// AC4: CUANDO el permiso ya está concedido (también limitado o provisional), o está negado para siempre o restringido, ENTONCES no se pide; CUANDO se pide ENTONCES el resultado distingue concedido de negado (negado para siempre cuenta como negado), y un fallo al consultar o pedir no deja la frecu en mal estado.
// AC5: CUANDO no hay tarjeta de la frecu (iOS, sin servicio nativo) ENTONCES no se pide el permiso.
// AC6: CUANDO se sale de la frecu, o se entra a otra, antes de que la voz termine de unirse o mientras el diálogo está abierto ENTONCES no se pide el permiso (si aún no se pidió) ni se vuelve a publicar la tarjeta.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/core/error/failure.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/network/domain/repositories/wifi_join_repository.dart';
import 'package:frecu/features/network/presentation/providers/network_provider.dart';
import 'package:frecu/features/permissions/domain/entities/app_permission.dart';
import 'package:frecu/features/permissions/domain/repositories/permission_repository.dart';
import 'package:frecu/features/permissions/presentation/providers/permission_provider.dart';
import 'package:frecu/features/room/data/datasources/foreground_service_datasource.dart';
import 'package:frecu/features/room/data/datasources/turn_credentials_datasource.dart';
import 'package:frecu/features/room/domain/entities/ice_server.dart';
import 'package:frecu/features/room/domain/entities/participant.dart';
import 'package:frecu/features/room/domain/entities/room.dart';
import 'package:frecu/features/room/domain/entities/room_reach.dart';
import 'package:frecu/features/room/domain/repositories/room_repository.dart';
import 'package:frecu/features/room/domain/repositories/voice_repository.dart';
import 'package:frecu/features/room/presentation/providers/room_provider.dart';
import 'package:frecu/features/room/presentation/providers/voice_provider.dart';
import 'package:mocktail/mocktail.dart';

class _MockRooms extends Mock implements RoomRepository {}

class _MockVoice extends Mock implements VoiceRepository {}

class _MockWifiJoin extends Mock implements WifiJoinRepository {}

/// Punto de encuentro que contesta enseguida sin TURN.
class _NoTurn extends TurnCredentialsDataSource {
  @override
  Future<List<IceServer>> fetch(String internetId) async => const [];
}

/// Permisos con el estado que la prueba decide; el diálogo contesta cuando
/// la prueba lo decide ([answer]).
class _Permissions implements PermissionRepository {
  Result<AppPermissionStatus> status = const Result.success(
    AppPermissionStatus.denied,
  );
  final List<AppPermission> checked = [];
  final List<AppPermission> requested = [];
  final List<Completer<Result<AppPermissionStatus>>> dialogs = [];

  void answer(AppPermissionStatus status) =>
      dialogs.last.complete(Result.success(status));

  @override
  Future<Result<AppPermissionStatus>> checkStatus(
    AppPermission permission,
  ) async {
    checked.add(permission);
    return status;
  }

  @override
  Future<Result<AppPermissionStatus>> request(AppPermission permission) {
    requested.add(permission);
    final dialog = Completer<Result<AppPermissionStatus>>();
    dialogs.add(dialog);
    return dialog.future;
  }

  @override
  Future<Result<Map<AppPermission, AppPermissionStatus>>> requestAll(
    List<AppPermission> permissions,
  ) => throw UnimplementedError();

  @override
  Future<bool> openAppSettings() => throw UnimplementedError();
}

Room _room({String? internetId}) => Room(
  id: 'room_1',
  name: 'Ruta 40',
  hostAddress: '192.168.49.1',
  port: 47800,
  accessCode: '1234',
  createdAt: DateTime(2026, 12, 2),
  internetId: internetId,
);

void main() {
  late _MockRooms rooms;
  late _MockVoice voice;
  late _MockWifiJoin wifi;
  late _Permissions permissions;
  late List<String> native;
  late ForegroundServiceDataSource card;
  late List<Completer<void>> meshes;
  String? localId;

  setUpAll(() => registerFallbackValue(RoomReach.local));

  ProviderContainer containerWith(ForegroundServiceDataSource service) =>
      ProviderContainer.test(
        overrides: [
          roomRepositoryProvider.overrideWithValue(rooms),
          voiceRepositoryProvider.overrideWithValue(voice),
          wifiJoinRepositoryProvider.overrideWithValue(wifi),
          turnCredentialsProvider.overrideWithValue(_NoTurn()),
          permissionRepositoryProvider.overrideWithValue(permissions),
          foregroundServiceDataSourceProvider.overrideWithValue(service),
        ],
      );

  setUp(() async {
    rooms = _MockRooms();
    voice = _MockVoice();
    wifi = _MockWifiJoin();
    permissions = _Permissions();
    native = [];
    meshes = [];
    localId = null;
    // Servicio nativo de prueba, ya en primer plano (lo arranca el
    // repositorio de la frecu al crear o unirse).
    card = ForegroundServiceDataSource(
      invoke: (method, _) async {
        native.add(method);
        return null;
      },
    );
    await card.startService(
      roomName: 'Ruta 40',
      status: ForegroundStatus.connected,
    );
    native.clear();

    when(() => rooms.localParticipantId).thenAnswer((_) => localId);
    when(() => rooms.watchParticipants()).thenAnswer(
      (_) => Stream.value([
        if (localId case final id?) Participant(id: id, displayName: 'Ana'),
      ]),
    );
    when(
      () => rooms.createRoom(
        name: any(named: 'name'),
        accessCode: any(named: 'accessCode'),
        displayName: any(named: 'displayName'),
        note: any(named: 'note'),
        reach: any(named: 'reach'),
      ),
    ).thenAnswer((_) async {
      localId = 'host_1';
      return Result.success(_room());
    });
    when(
      () => rooms.joinRoom(
        hostAddress: any(named: 'hostAddress'),
        port: any(named: 'port'),
        accessCode: any(named: 'accessCode'),
        displayName: any(named: 'displayName'),
      ),
    ).thenAnswer((_) async {
      localId = 'peer_2';
      return Result.success(_room());
    });
    when(
      () => rooms.joinInternetRoom(
        internetId: any(named: 'internetId'),
        accessCode: any(named: 'accessCode'),
        displayName: any(named: 'displayName'),
      ),
    ).thenAnswer((_) async {
      localId = 'peer_3';
      return Result.success(_room(internetId: 'ruta40'));
    });
    when(rooms.leaveRoom).thenAnswer((_) async {
      localId = null;
      return const Result<void>.success(null);
    });
    when(() => wifi.route(any())).thenAnswer((_) async => true);
    when(wifi.release).thenAnswer((_) async {});
    // La voz se une (y pide el micrófono) cuando la prueba lo decide.
    when(
      () => voice.joinMesh(
        localPeerId: any(named: 'localPeerId'),
        peerIds: any(named: 'peerIds'),
        iceServers: any(named: 'iceServers'),
      ),
    ).thenAnswer((_) {
      final mesh = Completer<void>();
      meshes.add(mesh);
      return mesh.future;
    });
    when(voice.leaveMesh).thenAnswer((_) async {});
    when(() => voice.setInBackground(any())).thenReturn(null);
  });

  Future<Result<Room>> create(ProviderContainer container) => container
      .read(roomNotifierProvider.notifier)
      .createRoom(name: 'Ruta 40', accessCode: '1234');

  /// Termina de unir la voz más reciente.
  Future<void> voiceJoined() async {
    meshes.last.complete();
    await pumpEventQueue();
  }

  test('AC1: al abrir la frecu, pide el permiso una vez, después de unirse '
      'la voz, sin retrasar la frecu', () async {
    final container = containerWith(card);

    final result = await create(container);
    await pumpEventQueue();

    expect(result.isSuccess, isTrue);
    expect(container.read(roomNotifierProvider), isNotNull);
    // La voz aún pide el micrófono: no se pide otro permiso a la vez.
    expect(meshes, hasLength(1));
    expect(permissions.requested, isEmpty);

    await voiceJoined();

    expect(permissions.requested, [AppPermission.notification]);
    expect(container.read(roomNotifierProvider), isNotNull);

    permissions.answer(AppPermissionStatus.denied);
    await pumpEventQueue();
    expect(permissions.requested, hasLength(1));
  });

  test('AC2: al entrar como invitado por IP o QR, pide el permiso una vez '
      'tras unirse la voz', () async {
    final container = containerWith(card);

    final result = await container
        .read(roomNotifierProvider.notifier)
        .joinRoom(
          hostAddress: '192.168.49.1',
          port: 47800,
          accessCode: '1234',
          displayName: 'Ana',
        );
    await pumpEventQueue();

    expect(result.isSuccess, isTrue);
    expect(permissions.requested, isEmpty);

    await voiceJoined();

    expect(permissions.requested, [AppPermission.notification]);
  });

  test('AC2: al entrar a una frecu por internet, pide el permiso una vez '
      'tras unirse la voz', () async {
    final container = containerWith(card);

    final result = await container
        .read(roomNotifierProvider.notifier)
        .joinInternetRoom(
          internetId: 'ruta40',
          accessCode: '1234',
          displayName: 'Ana',
        );
    await pumpEventQueue();

    expect(result.isSuccess, isTrue);
    expect(permissions.requested, isEmpty);

    await voiceJoined();

    expect(permissions.requested, [AppPermission.notification]);
  });

  test('AC3: si la persona lo concede, vuelve a publicar la tarjeta', () async {
    final container = containerWith(card);
    await create(container);
    await pumpEventQueue();
    await voiceJoined();

    permissions.answer(AppPermissionStatus.granted);
    await pumpEventQueue();

    expect(native, contains('refresh'));
    expect(container.read(roomNotifierProvider), isNotNull);
  });

  test('AC3: si lo niega, la frecu sigue y no se publica nada', () async {
    final container = containerWith(card);
    await create(container);
    await pumpEventQueue();
    await voiceJoined();

    permissions.answer(AppPermissionStatus.permanentlyDenied);
    await pumpEventQueue();

    expect(native, isNot(contains('refresh')));
    expect(container.read(roomNotifierProvider), isNotNull);
  });

  test('AC4: ya concedido, o negado para siempre, no se pide', () async {
    for (final status in [
      AppPermissionStatus.granted,
      AppPermissionStatus.permanentlyDenied,
      AppPermissionStatus.restricted,
    ]) {
      permissions.status = Result.success(status);
      final container = containerWith(card);
      await create(container);
      await pumpEventQueue();
      await voiceJoined();

      expect(permissions.checked, isNotEmpty);
      expect(permissions.requested, isEmpty);
      expect(native, isNot(contains('refresh')));
      container.dispose();
    }
  });

  test('AC4: un fallo al consultar el permiso no toca la frecu', () async {
    permissions.status = const Result.failure(
      Failure.unexpected(message: 'sin plugin'),
    );
    final container = containerWith(card);
    await create(container);
    await pumpEventQueue();
    await voiceJoined();

    expect(permissions.requested, isEmpty);
    expect(container.read(roomNotifierProvider), isNotNull);
  });

  test('AC5: sin tarjeta de la frecu (iOS) no se pide', () async {
    final container = containerWith(ForegroundServiceDataSource());
    await create(container);
    await pumpEventQueue();
    await voiceJoined();

    expect(permissions.checked, isEmpty);
    expect(permissions.requested, isEmpty);
    expect(container.read(roomNotifierProvider), isNotNull);
  });

  test('AC6: si se sale antes de que la voz se una, no se pide', () async {
    final container = containerWith(card);
    await create(container);
    await pumpEventQueue();

    await container.read(roomNotifierProvider.notifier).leaveRoom();
    await voiceJoined();

    expect(permissions.checked, isEmpty);
    expect(permissions.requested, isEmpty);
  });

  test('AC6: si se sale con el diálogo abierto, concederlo no vuelve a '
      'publicar la tarjeta', () async {
    final container = containerWith(card);
    await create(container);
    await pumpEventQueue();
    await voiceJoined();
    expect(permissions.requested, hasLength(1));

    await container.read(roomNotifierProvider.notifier).leaveRoom();
    permissions.answer(AppPermissionStatus.granted);
    await pumpEventQueue();

    expect(native, isNot(contains('refresh')));
  });
}
