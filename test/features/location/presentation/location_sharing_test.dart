// Ubicación (corte 4 de la épica de hardware V1): compartir es voluntario;
// al activarlo se pide el permiso y, sin él, no se comparte. Con posiciones
// propias y ajenas da la distancia y el rumbo, y avisa quién se quedó atrás.
// En la malla, la distancia va bajo el nombre y «Atrás» en ámbar.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/location/domain/entities/geo_point.dart';
import 'package:frecu/features/location/domain/repositories/location_repository.dart';
import 'package:frecu/features/location/presentation/location_labels.dart';
import 'package:frecu/features/location/presentation/providers/location_provider.dart';
import 'package:frecu/features/permissions/domain/entities/app_permission.dart';
import 'package:frecu/features/permissions/domain/repositories/permission_repository.dart';
import 'package:frecu/features/permissions/presentation/providers/permission_provider.dart';
import 'package:frecu/features/room/domain/entities/participant.dart';
import 'package:frecu/features/room/domain/repositories/room_repository.dart';
import 'package:frecu/features/room/presentation/providers/room_provider.dart';
import 'package:frecu/features/room/presentation/widgets/room_mesh_scene.dart';
import 'package:frecu/i18n/strings.g.dart';
import 'package:mocktail/mocktail.dart';

class _MockRooms extends Mock implements RoomRepository {}

class _FakeLocation implements LocationRepository {
  final StreamController<Map<String, GeoPoint>> peers =
      StreamController<Map<String, GeoPoint>>.broadcast();
  final StreamController<GeoPoint> own = StreamController<GeoPoint>.broadcast();
  bool sharing = false;

  /// Si está, el GPS enciende pero el arranque espera a la prueba.
  Completer<void>? starting;

  @override
  bool get isSharing => sharing;

  @override
  Stream<Map<String, GeoPoint>> watchPeers() => peers.stream;

  @override
  Stream<GeoPoint> watchOwn() => own.stream;

  @override
  Future<Result<void>> startSharing() async {
    sharing = true;
    await starting?.future;
    return const Result.success(null);
  }

  @override
  Future<void> stopSharing() async => sharing = false;
}

class _FakePermissions implements PermissionRepository {
  _FakePermissions(this.answer);

  final AppPermissionStatus answer;
  final List<AppPermission> requested = [];

  /// Si está, el permiso queda abierto hasta que la prueba lo responda.
  Completer<AppPermissionStatus>? pending;

  @override
  Future<Result<AppPermissionStatus>> checkStatus(AppPermission p) async =>
      Result.success(answer);

  @override
  Future<Result<AppPermissionStatus>> request(AppPermission p) async {
    requested.add(p);
    final open = pending;
    return Result.success(open == null ? answer : await open.future);
  }

  @override
  Future<Result<Map<AppPermission, AppPermissionStatus>>> requestAll(
    List<AppPermission> permissions,
  ) async => Result.success({for (final p in permissions) p: answer});

  @override
  Future<bool> openAppSettings() async => true;
}

/// Punto a tantos metros al norte de un origen en el ecuador (aprox.).
GeoPoint _north(double meters) => GeoPoint(lat: meters / 111195, lon: 0);

void main() {
  setUp(() => LocaleSettings.setLocaleSync(AppLocale.es));

  late _FakeLocation location;
  late _FakePermissions permissions;
  late _MockRooms rooms;

  /// Contenedor con el permiso [answer]; [localId] nulo es sin frecu.
  ProviderContainer containerWith(
    AppPermissionStatus answer, {
    String? localId = 'me',
  }) {
    location = _FakeLocation();
    permissions = _FakePermissions(answer);
    rooms = _MockRooms();
    when(() => rooms.localParticipantId).thenReturn(localId);
    final container = ProviderContainer(
      overrides: [
        locationRepositoryProvider.overrideWithValue(location),
        permissionRepositoryProvider.overrideWithValue(permissions),
        roomRepositoryProvider.overrideWithValue(rooms),
      ],
    )..listen(locationSharingProvider, (_, _) {});
    addTearDown(container.dispose);
    return container;
  }

  test('sin permiso no comparte', () async {
    final container = containerWith(AppPermissionStatus.denied);

    final outcome = await container
        .read(locationSharingProvider.notifier)
        .setSharing(on: true);

    expect(outcome, ShareLocationOutcome.denied);
    expect(location.sharing, isFalse);
    expect(container.read(locationSharingProvider).sharing, isFalse);
  });

  test('negado para siempre pide ir a los ajustes', () async {
    final container = containerWith(AppPermissionStatus.permanentlyDenied);

    expect(
      await container
          .read(locationSharingProvider.notifier)
          .setSharing(on: true),
      ShareLocationOutcome.deniedForever,
    );
  });

  test('con permiso comparte y da distancia y rumbo a cada uno', () async {
    final container = containerWith(AppPermissionStatus.granted);
    final notifier = container.read(locationSharingProvider.notifier);

    expect(await notifier.setSharing(on: true), ShareLocationOutcome.sharing);
    location.own.add(_north(0));
    location.peers.add({'ana': _north(120)});
    await Future<void>.delayed(Duration.zero);

    final state = container.read(locationSharingProvider);
    expect(state.sharing, isTrue);
    final towards = state.towards('ana')!;
    expect(towards.meters, closeTo(120, 1));
    expect(towardsLabel(towards), '120 m N');

    await notifier.setSharing(on: false);
    expect(container.read(locationSharingProvider).own, isNull);
    expect(location.sharing, isFalse);
  });

  // Épica de fluidez, corte C7: la ubicación no pasa a la frecu siguiente.
  test('AC2: si se sale con el permiso abierto, al concederlo no enciende el '
      'GPS ni se comparte en la frecu siguiente', () async {
    final container = containerWith(AppPermissionStatus.granted);
    final notifier = container.read(locationSharingProvider.notifier);
    final asked = permissions.pending = Completer<AppPermissionStatus>();

    final outcome = notifier.setSharing(on: true);
    await Future<void>.delayed(Duration.zero);
    when(() => rooms.localParticipantId).thenReturn(null);
    await notifier.stop();
    asked.complete(AppPermissionStatus.granted);

    expect(await outcome, ShareLocationOutcome.failed);
    expect(location.sharing, isFalse);

    // La frecu siguiente.
    when(() => rooms.localParticipantId).thenReturn('me2');
    expect(container.read(locationSharingProvider).sharing, isFalse);
    expect(location.sharing, isFalse);
  });

  test('AC2: si se sale mientras arranca el GPS, lo apaga de nuevo y no '
      'queda compartiendo', () async {
    final container = containerWith(AppPermissionStatus.granted);
    final notifier = container.read(locationSharingProvider.notifier);
    final gps = location.starting = Completer<void>();

    final outcome = notifier.setSharing(on: true);
    await Future<void>.delayed(Duration.zero);
    expect(location.sharing, isTrue);
    await notifier.stop();
    gps.complete();

    expect(await outcome, ShareLocationOutcome.failed);
    expect(location.sharing, isFalse);
    expect(container.read(locationSharingProvider).sharing, isFalse);
  });

  test('AC3: sin frecu no pide el permiso ni enciende el GPS', () async {
    final container = containerWith(AppPermissionStatus.granted, localId: null);

    final outcome = await container
        .read(locationSharingProvider.notifier)
        .setSharing(on: true);

    expect(outcome, ShareLocationOutcome.failed);
    expect(permissions.requested, isEmpty);
    expect(location.sharing, isFalse);
    expect(container.read(locationSharingProvider).sharing, isFalse);
  });

  group('etiquetas', () {
    test('metros de 10 en 10 y kilómetros con un decimal', () {
      expect(distanceLabel(3), '10 m');
      expect(distanceLabel(124), '120 m');
      expect(distanceLabel(1240), '1,2 km');
    });

    test('en inglés, punto decimal y rumbos en inglés', () async {
      await LocaleSettings.setLocale(AppLocale.en);
      expect(distanceLabel(1240), '1.2 km');
      expect(compassLabel(225), 'SW');
      expect(compassLongLabel(270), 'west');
    });
  });

  group('malla', () {
    const ana = Participant(id: 'ana', displayName: 'Ana');
    const host = Participant(id: 'h', displayName: 'Andrés', isHost: true);

    test('la distancia va bajo el nombre; con el anfitrión, tras su papel', () {
      final nodes = buildMeshNodes(
        participants: const [ana, host],
        slots: const {'ana': 1, 'h': 2},
        localId: 'me',
        distances: const {'ana': '120 m N', 'h': '45 m NE'},
      );
      expect(nodes[1]!.distance, '120 m N');
      expect(meshCaption(nodes[1]!), MeshCaption.distance);
      expect(meshCaption(nodes[2]!), MeshCaption.hostDistance);
    });

    test('quien se quedó atrás dice «Atrás» y sus aristas van punteadas', () {
      final nodes = buildMeshNodes(
        participants: const [ana, host],
        slots: const {'ana': 1, 'h': 2},
        localId: 'me',
        distances: const {'ana': '850 m S'},
        behind: const {'ana'},
      );
      expect(meshCaption(nodes[1]!), MeshCaption.behind);
      expect(meshEdges(nodes).single.weak, isTrue);
    });
  });
}
