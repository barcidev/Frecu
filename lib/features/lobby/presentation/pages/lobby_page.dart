import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frecu/app/router/app_router.gr.dart';
import 'package:frecu/core/design/icons/fr_icons.dart';
import 'package:frecu/core/design/widgets/fr_scaffold.dart';
import 'package:frecu/core/design/widgets/fr_toast.dart';
import 'package:frecu/core/error/failure.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/core/usecase/usecase.dart';
import 'package:frecu/features/ads/presentation/widgets/lobby_ad_banner.dart';
import 'package:frecu/features/app_update/presentation/providers/app_update_provider.dart';
import 'package:frecu/features/bluetooth_invite/presentation/providers/bluetooth_invite_provider.dart';
import 'package:frecu/features/lobby/domain/entities/nearby_room.dart';
import 'package:frecu/features/lobby/domain/usecases/merge_nearby_rooms.dart';
import 'package:frecu/features/lobby/presentation/providers/discovery_provider.dart';
import 'package:frecu/features/lobby/presentation/providers/invite_links_provider.dart';
import 'package:frecu/features/lobby/presentation/providers/resolve_invite_link_provider.dart';
import 'package:frecu/features/lobby/presentation/widgets/ip_join_sheet.dart';
import 'package:frecu/features/lobby/presentation/widgets/lobby_sections.dart';
import 'package:frecu/features/lobby/presentation/widgets/lobby_tuner.dart';
import 'package:frecu/features/lobby/presentation/widgets/nearby_room_tile.dart';
import 'package:frecu/features/lobby/presentation/widgets/pin_join_sheet.dart';
import 'package:frecu/features/lobby/presentation/widgets/rise_in.dart';
import 'package:frecu/features/network/domain/entities/network_state.dart';
import 'package:frecu/features/network/presentation/providers/network_provider.dart';
import 'package:frecu/features/nfc_invite/presentation/providers/nfc_invite_provider.dart';
import 'package:frecu/features/nfc_invite/presentation/widgets/nfc_join_sheet.dart';
import 'package:frecu/features/room/domain/entities/room.dart';
import 'package:frecu/features/room/domain/entities/room_reach.dart';
import 'package:frecu/features/room/presentation/providers/room_provider.dart';
import 'package:frecu/i18n/strings.g.dart';

/// Inicio en Portadora (pantalla `lobby` del prototipo): la marca, el
/// estado de la red local y Ajustes; el sintonizador de dos octavas con un
/// pico por frecu cercana; la lista de frecus o la búsqueda vacía, o el
/// aviso sin red; y abajo Crear frecu, Escanear y Conectar por IP.
///
/// Tocar una frecu la elige (tarjeta encendida y aguja a su nota) y, cuando
/// la aguja llega, abre la hoja de código ([PinJoinSheet]); Conectar por IP
/// abre [IpJoinSheet]. La elección sigue hasta cerrar la hoja sin unirse,
/// hasta volver de la frecu o hasta que esa frecu desaparece de la lista.
///
/// El inicio sigue montado debajo de la frecu activa: mientras dura, la
/// búsqueda queda en pausa ([nearbyRoomsProvider]) y, cuando termina, retira
/// su anuncio mDNS (`StopPublishingRoom`) y vuelve a buscar. Si la búsqueda
/// no puede empezar, lo dice y la reintenta cada [searchRetry].
@RoutePage()
class LobbyPage extends ConsumerStatefulWidget {
  /// Constructor constante.
  const LobbyPage({super.key});

  /// Espera entre elegir una frecu y abrir su hoja: la aguja llega a su
  /// nota. Con movimiento reducido el sistema la acorta.
  static const Duration pickDelay = Duration(milliseconds: 380);

  /// Espera antes de reintentar una búsqueda que no pudo empezar.
  static const Duration searchRetry = Duration(seconds: 5);

  @override
  ConsumerState<LobbyPage> createState() => _LobbyPageState();
}

class _LobbyPageState extends ConsumerState<LobbyPage>
    with SingleTickerProviderStateMixin {
  /// Estado de la red local; hasta el primer valor no se sabe.
  late final Stream<NetworkState> _network;

  /// Espera de [LobbyPage.pickDelay] entre elegir y abrir la hoja.
  late final AnimationController _pick = AnimationController(
    vsync: this,
    duration: LobbyPage.pickDelay,
  );

  /// Reintento programado de la búsqueda.
  Timer? _retry;

  /// Frecu elegida.
  String? _selectedRoomId;

  /// Enlaces de invitación que abren la app (y, en Android, NFC).
  StreamSubscription<Uri>? _links;

  @override
  void initState() {
    super.initState();
    _network = ref.read(networkRepositoryProvider).watchNetworkState();
    ref
      ..listenManual<Room?>(roomNotifierProvider, _onRoomChanged)
      ..listenManual<AsyncValue<List<NearbyRoom>>>(
        nearbyRoomsProvider,
        _onRooms,
        fireImmediately: true,
      )
      ..listenManual<AsyncValue<List<NearbyRoom>>>(
        bluetoothNearbyRoomsProvider,
        (_, _) => _dropMissingSelection(),
      );
    _links = ref
        .read(inviteLinksProvider)
        .watch()
        .listen((link) => unawaited(_onLink(link)));
    // Versión nueva en Google Play: una vez por ejecución, solo en Android.
    unawaited(ref.read(appUpdateCoordinatorProvider)?.checkOnce());
  }

  @override
  void dispose() {
    unawaited(_links?.cancel());
    _retry?.cancel();
    _pick.dispose();
    super.dispose();
  }

  /// Un enlace de invitación (o, en Android, NFC) abre su tarjeta como un
  /// QR leído; con una frecu activa, también si empezó mientras se
  /// resolvía, se ignora. El enlace https se convierte antes en la
  /// invitación (el corto, preguntando su alias); si no se puede, lo avisa.
  Future<void> _onLink(Uri link) async {
    if (!mounted || ref.read(roomNotifierProvider) != null) return;
    final resolved = await ref.read(resolveInviteLinkProvider)(link);
    if (!mounted || ref.read(roomNotifierProvider) != null) return;
    switch (resolved) {
      case Success(:final data):
        unawaited(context.router.push(ScanQrRoute(invite: data)));
      case FailureResult(:final failure):
        showFrToast(
          context,
          FrToast.drawn(icon: FrIcons.alert, message: _linkFailure(failure)),
        );
    }
  }

  /// Por qué no se pudo abrir el enlace: la frecu ya no está al aire, no
  /// hay internet, la versión es incompatible o al enlace le falta el código.
  static String _linkFailure(Failure failure) => failure.maybeWhen(
    hostUnreachable: () => t.lobby.join.link.offAir,
    network: (_) => t.lobby.join.link.unreachable,
    versionMismatch: () => t.lobby.join.versionMismatch,
    orElse: () => t.lobby.join.link.missingCode,
  );

  /// Lee la invitación por NFC y la abre como un QR leído.
  Future<void> _joinByNfc() async {
    final invite = await NfcJoinSheet.show(context);
    if (invite == null || !mounted) return;
    unawaited(context.router.push(ScanQrRoute(invite: invite)));
  }

  /// Abre la hoja de conexión por IP y, si se une, la frecu activa.
  Future<void> _joinByIp() async {
    final room = await IpJoinSheet.show(context);
    _open(room);
  }

  /// Elige [room] y, cuando la aguja llega a su nota, abre su hoja de
  /// código; si se une, la frecu activa, y si la cierra, la suelta.
  Future<void> _select(NearbyRoom room) async {
    setState(() => _selectedRoomId = room.roomId);
    try {
      await _pick.forward(from: 0).orCancel;
    } on TickerCanceled {
      // Otra elección empezó su espera, o el inicio se cerró.
      return;
    }
    if (!mounted || _selectedRoomId != room.roomId) return;
    final joined = await PinJoinSheet.show(context, room);
    if (!mounted) return;
    if (joined == null) {
      _deselect();
    } else {
      _open(joined);
    }
  }

  void _deselect() {
    if (_selectedRoomId != null) setState(() => _selectedRoomId = null);
  }

  void _open(Room? room) {
    if (room == null || !mounted) return;
    unawaited(context.router.push(RoomRoute(roomId: room.id)));
  }

  Future<void> _openWifiSettings() async {
    await ref.read(systemSettingsRepositoryProvider).openWifiSettings();
  }

  /// Cuando la frecu activa termina, retira su anuncio (si este teléfono la
  /// anunciaba) y suelta la elección. Si este teléfono empieza a llevar una
  /// frecu local por un traspaso, la anuncia con el puerto de su servidor; si
  /// deja de llevarla sin salir, retira su anuncio.
  void _onRoomChanged(Room? previous, Room? next) {
    if (previous == null) return;
    if (next == null) {
      unawaited(ref.read(stopPublishingRoomProvider)(const NoParams()));
      _deselect();
      return;
    }
    if (previous.id != next.id || previous.hosting == next.hosting) return;
    if (!next.hosting) {
      unawaited(ref.read(stopPublishingRoomProvider)(const NoParams()));
      return;
    }
    // Por internet no se anuncia en la red local.
    if (next.reach != RoomReach.local) return;
    unawaited(
      ref
          .read(discoveryRepositoryProvider)
          .publishRoom(
            roomId: next.id,
            name: next.name,
            port: next.port,
            note: next.note,
          ),
    );
  }

  /// Suelta la frecu elegida si desaparece y reintenta la búsqueda si no
  /// pudo empezar.
  void _onRooms(
    AsyncValue<List<NearbyRoom>>? previous,
    AsyncValue<List<NearbyRoom>> next,
  ) {
    _dropMissingSelection(local: next);
    if (next.hasError && !next.isLoading) _scheduleRetry();
  }

  /// Suelta la frecu elegida si ya no está en la red ni por Bluetooth.
  void _dropMissingSelection({AsyncValue<List<NearbyRoom>>? local}) {
    final selected = _selectedRoomId;
    if (selected == null) return;
    final rooms = _merged(local ?? ref.read(nearbyRoomsProvider));
    if (!rooms.any((room) => room.roomId == selected)) _deselect();
  }

  /// Frecus de la búsqueda; si no pudo empezar, ninguna: sin búsqueda en
  /// marcha la lista anterior ya no es fiable.
  static List<NearbyRoom> _roomsOf(AsyncValue<List<NearbyRoom>> search) =>
      search.hasError ? const [] : search.value ?? const [];

  /// Las de la red [local] y, de las que no están en ella, las encontradas
  /// por Bluetooth.
  List<NearbyRoom> _merged(AsyncValue<List<NearbyRoom>> local) =>
      mergeNearbyRooms(
        _roomsOf(local),
        ref.read(bluetoothNearbyRoomsProvider).value ?? const [],
      );

  void _scheduleRetry() {
    _retry?.cancel();
    _retry = Timer(LobbyPage.searchRetry, () {
      _retry = null;
      if (mounted) ref.invalidate(nearbyRoomsProvider);
    });
  }

  @override
  Widget build(BuildContext context) {
    final search = ref.watch(nearbyRoomsProvider);
    final rooms = mergeNearbyRooms(
      _roomsOf(search),
      ref.watch(bluetoothNearbyRoomsProvider).value ?? const [],
    );
    final failed = search.hasError;
    final selected = rooms
        .where((room) => room.roomId == _selectedRoomId)
        .firstOrNull;
    return StreamBuilder<NetworkState>(
      stream: _network,
      builder: (context, snapshot) {
        final network = snapshot.data;
        final offline = rooms.isEmpty && network is NetworkDisconnected;
        return FrScaffold(
          dock: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LobbyDock(
                onJoinByIp: _joinByIp,
                onJoinByNfc: ref.watch(nfcSupportedProvider).value ?? false
                    ? _joinByNfc
                    : null,
              ),
              const LobbyAdBanner(),
            ],
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LobbyHeader(network: network),
              LobbyHeading(count: rooms.length),
              LobbyTuner(
                notes: rooms.map((room) => room.note).nonNulls.toList(),
                signalCount: rooms.length,
                selected: selected?.note,
                paused: offline || failed,
              ),
              Expanded(
                child: rooms.isNotEmpty
                    ? _roomList(rooms)
                    : offline
                    ? LobbyOfflineNotice(onOpenSettings: _openWifiSettings)
                    : LobbyEmptySearch(failed: failed),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Una tarjeta por frecu cercana, que entra con `rise`; la elegida,
  /// encendida.
  Widget _roomList(List<NearbyRoom> rooms) => ListView.separated(
    // Abajo deja ver la última tarjeta sobre el dock y el banner.
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 264),
    // Con alguna encontrada solo por Bluetooth, al final la pista de que el
    // código también conecta a su Wi-Fi.
    itemCount: rooms.length + (rooms.any((r) => r.viaBluetooth) ? 1 : 0),
    separatorBuilder: (_, _) => const SizedBox(height: 10),
    findItemIndexCallback: (key) {
      final index = rooms.indexWhere((room) => ValueKey(room.roomId) == key);
      return index < 0 ? null : index;
    },
    itemBuilder: (context, index) {
      if (index == rooms.length) return const LobbyBluetoothHint();
      final room = rooms[index];
      return RiseIn(
        key: ValueKey(room.roomId),
        delay: RiseIn.staggerOf(index),
        child: NearbyRoomTile(
          room: room,
          selected: room.roomId == _selectedRoomId,
          onPressed: () => _select(room),
        ),
      );
    },
  );
}
