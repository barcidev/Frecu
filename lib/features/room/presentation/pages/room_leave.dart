import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frecu/app/router/app_router.gr.dart';
import 'package:frecu/features/location/presentation/providers/location_provider.dart';
import 'package:frecu/features/room/domain/entities/room_status.dart';
import 'package:frecu/features/room/domain/entities/room_succession.dart';
import 'package:frecu/features/room/presentation/providers/room_provider.dart';
import 'package:frecu/features/room/presentation/widgets/leave_sheet.dart';
import 'package:frecu/features/room/presentation/widgets/room_closed_view.dart';
import 'package:frecu/features/room/presentation/widgets/room_handover.dart';

/// Salida de la frecu activa: la hoja de salir, el traspaso de la frecu, la
/// vuelta al inicio y el cierre que llega sin salir. La pantalla de cierre
/// la muestra la página.
class RoomLeave {
  /// Crea la salida de [rooms]; [location] deja de compartir la ubicación al
  /// cerrarse la frecu, [close] la cierra y muestra el cierre, [closed] dice
  /// si ya se ve el cierre y [colorOf] da el color de la firma de cada
  /// persona.
  RoomLeave({
    required this.rooms,
    required this.location,
    required this.close,
    required this.closed,
    required this.colorOf,
  });

  /// Gestor de la frecu, guardado para poder salir al desmontar la pantalla.
  final RoomNotifier rooms;

  /// Ubicación compartida, guardada para dejar de compartir al desmontar.
  final LocationSharing location;

  /// Cierra las hojas abiertas, suelta la frecu y muestra el cierre.
  final Future<void> Function(RoomClosureKind kind) close;

  /// Ya se ve la pantalla de cierre.
  final bool Function() closed;

  /// Color de la firma de cada persona en la malla.
  final PeerColor colorOf;

  /// Esta pantalla ya está saliendo de la frecu.
  bool leaving = false;

  /// Escucha con [ref] (en el `build`) el cierre de la frecu sin que esta
  /// persona salga, para mostrar el cierre, y «Salir» de la notificación
  /// (Android), que sale sin pedir confirmación; [host] dice si la persona
  /// propia es la anfitriona.
  void listen(
    BuildContext context,
    WidgetRef ref, {
    required bool Function() host,
  }) {
    _listenForClose(ref);
    _listenForNotificationLeave(context, ref, host);
  }

  /// «Salir» de la notificación (Android) sale sin pedir confirmación.
  void _listenForNotificationLeave(
    BuildContext context,
    WidgetRef ref,
    bool Function() host,
  ) {
    ref.listen<AsyncValue<int>>(notificationLeaveRequestsProvider, (_, next) {
      if (next.hasValue) unawaited(leave(context, host: host()));
    });
  }

  /// Muestra el cierre si la frecu se cierra sin que esta persona salga.
  void _listenForClose(WidgetRef ref) {
    ref.listen<AsyncValue<RoomStatus>>(roomStatusProvider, (previous, next) {
      next.value?.maybeWhen(
        closed: (reason) {
          unawaited(location.stop());
          if (reason == 'user_left') return;
          unawaited(
            close(
              reason != 'host_unreachable'
                  ? RoomClosureKind.closedByHost
                  : hostNetwork(ref)
                  ? RoomClosureKind.lostHostNetwork
                  : RoomClosureKind.lostHost,
            ),
          );
        },
        orElse: () {},
      );
    });
  }

  /// La red de la frecu la crea el teléfono del anfitrión: sin él, no hay.
  bool hostNetwork(WidgetRef ref) =>
      ref.read(roomNotifierProvider)?.hostOwnsNetwork ?? false;

  /// Confirma la salida con la hoja de salir: quien no es anfitrión vuelve
  /// al inicio y el anfitrión cierra la frecu y ve la pantalla de cierre.
  Future<void> confirm(
    BuildContext context,
    WidgetRef ref, {
    required bool host,
    required int others,
  }) async {
    if (host && others > 0 && heirs(ref) != null) {
      return _leaveWithHandover(context, ref, others);
    }
    final confirmed = await LeaveSheet.show(
      context,
      host: host,
      others: others,
      hostNetwork: hostNetwork(ref),
    );
    if (!confirmed || !context.mounted) return;
    await leave(context, host: host);
  }

  /// Quienes pueden recibir una frecu con traspaso (por internet, o local en
  /// una Wi-Fi que no crea el teléfono del anfitrión), en orden de sucesión;
  /// nulo si no se puede pasar. Quien entró desde el navegador no está en la
  /// sucesión: con solo ellos, la frecu se cierra.
  List<RoomMember>? heirs(WidgetRef ref) {
    final room = ref.read(roomNotifierProvider);
    final succession = ref.read(roomHandoverProvider)?.succession;
    if (room == null || !room.handover) return null;
    if (succession == null || !succession.handover) return null;
    final localId = ref.read(roomRepositoryProvider).localParticipantId;
    final members = [
      for (final member in succession.members)
        if (member.id != localId) member,
    ];
    return members.isEmpty ? null : members;
  }

  /// Salir de una frecu con traspaso: «¿Qué pasa con la frecu?» y, para que
  /// siga, «¿Quién lleva la frecu?»; quien sale vuelve al inicio.
  Future<void> _leaveWithHandover(
    BuildContext context,
    WidgetRef ref,
    int others,
  ) async {
    final choice = await HandoverChoiceSheet.show(context, others: others);
    if (choice == null || !context.mounted) return;
    final members = heirs(ref);
    if (choice == HandoverChoice.close || members == null) {
      return leave(context, host: true);
    }
    final peerId = await HandoverPickSheet.show(
      context,
      members: members,
      colorOf: colorOf,
    );
    if (peerId != null && context.mounted) await _handOver(context, peerId);
  }

  /// Pasa la frecu a [peerId] y vuelve al inicio; si no se pudo, sigue.
  Future<void> _handOver(BuildContext context, String peerId) async {
    if (leaving || closed()) return;
    leaving = true;
    final passed = await rooms.handOverAndLeave(peerId);
    if (!context.mounted) return;
    if (passed.isFailure) {
      leaving = false;
      return;
    }
    _exitToLobby(context);
  }

  /// Sale de la frecu como al confirmar la hoja de salir: el anfitrión la
  /// cierra para todos y ve el cierre; quien se unió vuelve al inicio.
  Future<void> leave(BuildContext context, {required bool host}) async {
    if (!context.mounted || leaving || closed()) return;
    if (host) return close(RoomClosureKind.hostClosed);
    leaving = true;
    await rooms.leaveRoom();
    if (!context.mounted) return;
    _exitToLobby(context);
  }

  /// Ya fuera de la frecu, vuelve al inicio.
  void _exitToLobby(BuildContext context) {
    // Ya fuera de la frecu: sale aunque la pantalla bloquee el Atrás.
    final router = context.router;
    if (router.canPop()) {
      router.pop();
    } else {
      unawaited(router.replaceAll([const LobbyRoute()]));
    }
  }
}
