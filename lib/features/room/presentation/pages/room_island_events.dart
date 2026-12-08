import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frecu/core/design/icons/fr_icons.dart';
import 'package:frecu/core/design/tokens/fr_colors.dart';
import 'package:frecu/core/design/widgets/fr_toast.dart';
import 'package:frecu/core/haptics/haptics.dart';
import 'package:frecu/features/location/presentation/providers/location_provider.dart';
import 'package:frecu/features/room/domain/entities/audio_route.dart';
import 'package:frecu/features/room/domain/entities/link_quality.dart';
import 'package:frecu/features/room/domain/entities/participant.dart';
import 'package:frecu/features/room/domain/entities/room_status.dart';
import 'package:frecu/features/room/presentation/providers/room_provider.dart';
import 'package:frecu/features/room/presentation/providers/voice_provider.dart';
import 'package:frecu/features/room/presentation/widgets/room_mesh_scene.dart';
import 'package:frecu/features/room/presentation/widgets/room_sheets.dart';
import 'package:frecu/features/room/presentation/widgets/room_talk.dart';
import 'package:frecu/features/settings/presentation/providers/vibration_provider.dart';
import 'package:frecu/i18n/strings.g.dart';

/// Avisos de la isla de la frecu activa: quién entra y quién sale, por dónde
/// sale el audio, señal débil, quién se quedó atrás y cuándo vuelve la
/// conexión (`App.event` del prototipo).
class RoomIslandEvents {
  /// Crea los avisos; [showEvent] muestra un aviso en la isla, [slots] da
  /// los lugares de la malla y [active] dice si la pantalla sigue en la
  /// frecu (montada y sin el cierre).
  RoomIslandEvents({
    required this.showEvent,
    required this.slots,
    required this.active,
  });

  /// Muestra un aviso en la isla.
  final void Function(RoomIslandEvent event) showEvent;

  /// Lugar de cada participante en la malla.
  final Map<String, int> Function() slots;

  /// La pantalla sigue montada y sin la pantalla de cierre.
  final bool Function() active;

  /// Ids que fueron de la persona propia (cambian al reconectar).
  final Set<String> ownIds = {};

  /// Escucha los cambios de la frecu con [ref] (en el `build`); los avisos
  /// en toast se muestran en [context].
  void listen(BuildContext context, WidgetRef ref) {
    ref
      ..listen<AsyncValue<List<Participant>>>(roomParticipantsProvider, (
        previous,
        next,
      ) {
        final before = previous?.value;
        final after = next.value;
        if (before == null || after == null || after.isEmpty) return;
        _onPeopleChanged(context, ref, before, after);
      })
      ..listen<AudioRoute>(
        voiceNotifierProvider.select((voice) => voice.audioRoute),
        (previous, next) {
          if (previous == null || previous == next) return;
          final device = ref.read(voiceNotifierProvider).bluetoothName;
          showEvent(
            RoomIslandEvent.route(
              name: audioRouteName(next, deviceName: device),
              icon: audioRouteIcon(next),
            ),
          );
        },
      )
      ..listen<Map<String, LinkQuality>>(
        voiceNotifierProvider.select((voice) => voice.peerQuality),
        (previous, next) => _onQualityChanged(ref, previous ?? const {}, next),
      )
      ..listen<Set<String>>(
        locationSharingProvider.select((location) => location.behind),
        (previous, next) => _onBehindChanged(ref, previous ?? const {}, next),
      )
      ..listen<AsyncValue<RoomStatus>>(roomStatusProvider, (previous, next) {
        final wasReconnecting =
            previous?.value?.maybeWhen(
              reconnecting: (_, _) => true,
              orElse: () => false,
            ) ??
            false;
        final connected =
            next.value?.maybeWhen(connected: () => true, orElse: () => false) ??
            false;
        if (wasReconnecting && connected) {
          showEvent(const RoomIslandEvent.recovered());
        }
      });
  }

  /// «X · señal débil» cuando el enlace con alguien pasa a débil; avisa una
  /// vez por cada caída, y nada mientras sigue débil.
  void _onQualityChanged(
    WidgetRef ref,
    Map<String, LinkQuality> before,
    Map<String, LinkQuality> after,
  ) {
    final people = ref.read(roomParticipantsProvider).value ?? const [];
    for (final MapEntry(key: id, value: quality) in after.entries) {
      if (quality != LinkQuality.weak || before[id] == LinkQuality.weak) {
        continue;
      }
      final person = people.where((p) => p.id == id).firstOrNull;
      if (person == null) continue;
      showEvent(RoomIslandEvent.weak(name: person.displayName));
      return;
    }
  }

  /// «X se quedó atrás» (y vibra) cuando alguien más pasa a estar atrás.
  void _onBehindChanged(WidgetRef ref, Set<String> before, Set<String> after) {
    final people = ref.read(roomParticipantsProvider).value ?? const [];
    final localId = ref.read(roomRepositoryProvider).localParticipantId;
    for (final id in after.difference(before)) {
      if (id == localId) continue;
      final person = people.where((p) => p.id == id).firstOrNull;
      if (person == null) continue;
      showEvent(RoomIslandEvent.behind(name: person.displayName));
      unawaited(ref.read(vibrationProvider)(HapticPattern.alert));
      return;
    }
  }

  /// «X se unió» o «X salió»; los ids propios (que cambian al reconectar) no
  /// cuentan.
  void _onPeopleChanged(
    BuildContext context,
    WidgetRef ref,
    List<Participant> before,
    List<Participant> after,
  ) {
    final localId = ref.read(roomRepositoryProvider).localParticipantId;
    if (localId != null) ownIds.add(localId);
    final beforeIds = {for (final p in before) p.id};
    final afterIds = {for (final p in after) p.id};
    final joined = [
      for (final p in after)
        if (!beforeIds.contains(p.id) && !ownIds.contains(p.id)) p,
    ];
    // El anfitrión solo sale de una frecu que sigue cuando la pasa: eso lo
    // avisa el cambio de anfitrión.
    final left = [
      for (final p in before)
        if (!afterIds.contains(p.id) && !ownIds.contains(p.id) && !p.isHost) p,
    ];
    if (joined.isNotEmpty) {
      final person = joined.last;
      if (person.web) return _showWebJoined(context, person);
      final slots = assignMeshSlots(
        previous: this.slots(),
        participants: after,
        localId: localId,
      );
      final node = MeshNode(
        id: person.id,
        name: person.displayName,
        slot: slots[person.id] ?? 0,
      );
      showEvent(
        RoomIslandEvent.joined(
          name: person.displayName,
          color: meshNodeColor(FrColors.dark, node),
        ),
      );
    } else if (left.isNotEmpty) {
      showEvent(RoomIslandEvent.left(name: left.last.displayName));
    }
  }

  /// «X entró desde el navegador», con el globo, en lugar de «X se unió»:
  /// quien entra sin la app no oye con la pantalla apagada.
  void _showWebJoined(BuildContext context, Participant person) {
    if (!active()) return;
    showFrToast(
      context,
      FrToast.drawn(
        icon: FrIcons.globe,
        message: t.room.mesh.browserJoined(name: person.displayName),
      ),
    );
  }
}
