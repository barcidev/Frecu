import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frecu/core/design/icons/fr_icons.dart';
import 'package:frecu/core/design/widgets/fr_banner.dart';
import 'package:frecu/features/location/presentation/location_labels.dart';
import 'package:frecu/features/location/presentation/providers/location_provider.dart';
import 'package:frecu/features/location/presentation/widgets/sharing_location_tag.dart';
import 'package:frecu/features/room/domain/entities/audio_route.dart';
import 'package:frecu/features/room/domain/entities/participant.dart';
import 'package:frecu/features/room/domain/entities/room.dart';
import 'package:frecu/features/room/domain/entities/room_status.dart';
import 'package:frecu/features/room/domain/entities/talk_mode.dart';
import 'package:frecu/features/room/presentation/providers/room_provider.dart';
import 'package:frecu/features/room/presentation/providers/voice_provider.dart';
import 'package:frecu/features/room/presentation/widgets/audio_route_pill.dart';
import 'package:frecu/features/room/presentation/widgets/internet_room_tag.dart';
import 'package:frecu/features/room/presentation/widgets/room_handover.dart';
import 'package:frecu/features/room/presentation/widgets/room_mesh.dart';
import 'package:frecu/features/room/presentation/widgets/room_network_notice.dart';
import 'package:frecu/features/room/presentation/widgets/room_note_chip.dart';
import 'package:frecu/features/share_audio/presentation/providers/share_audio_provider.dart';
import 'package:frecu/i18n/strings.g.dart';

/// Malla de la frecu con quién habla, sus etiquetas de abajo y, encima,
/// el aviso de eco (micrófono abierto con altavoz).
class RoomMeshArea extends ConsumerWidget {
  /// Crea la zona de la malla.
  const RoomMeshArea({
    required this.participants,
    required this.localId,
    required this.status,
    required this.voice,
    required this.onInvite,
    required this.levels,
    required this.colorOf,
    required this.micUnavailable,
    required this.onDismissMic,
    super.key,
  });

  /// Personas de la frecu como se ven.
  final List<Participant> participants;

  /// Id de la persona propia.
  final String? localId;

  /// Estado de la frecu como se ve.
  final RoomStatus? status;

  /// Lo que la pantalla muestra de la voz.
  final VoiceState voice;

  /// Abre la hoja de invitar; nulo sin frecu.
  final VoidCallback? onInvite;

  /// Nivel de voz de cada persona por id; la malla lo lee sin reconstruirse.
  final ValueListenable<Map<String, double>> levels;

  /// Color de la firma de cada persona en la malla.
  final PeerColor colorOf;

  /// El micrófono no se pudo usar y el aviso no se cerró.
  final bool micUnavailable;

  /// Cierra el aviso de micrófono no disponible.
  final VoidCallback onDismissMic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final room = ref.watch(roomNotifierProvider);
    final me = participants.where((p) => p.id == localId).firstOrNull;
    // En la red de la frecu (sin internet) no hay ruta hasta quienes
    // entraron por internet.
    final cutRemotes = room?.wifi != null && !(me?.remote ?? false);
    return Stack(
      children: [
        Positioned.fill(
          child: Center(child: _mesh(cutRemotes: cutRemotes)),
        ),
        ..._bottomTags(room),
        Positioned(left: 14, right: 14, top: 0, child: _notices(ref)),
      ],
    );
  }

  /// La malla; los niveles de voz le llegan por [levels], sin reconstruirla.
  Widget _mesh({required bool cutRemotes}) => Consumer(
    builder: (context, ref, _) {
      final location = ref.watch(locationSharingProvider);
      final share = ref.watch(
        sharedAudioProvider.select((audio) => audio.share),
      );
      return RoomMesh(
        participants: participants,
        localParticipantId: localId,
        speakingPeers: voice.speakingPeers,
        localTalking: voice.selfSpeaking,
        liveLevels: levels,
        status: status,
        onInvite: onInvite,
        distances: {
          for (final id in location.peers.keys)
            if (location.towards(id) case final towards?)
              id: towardsLabel(towards),
        },
        behind: location.behind,
        cutRemotes: cutRemotes,
        sharingPeerId: share == null
            ? null
            : share.mine
            ? localId
            : share.sharerId,
      );
    },
  );

  /// Etiquetas bajo la malla: la tarjeta de la nota abajo a la izquierda
  /// (fuera de la cabecera, para no quitarle ancho al título) y, simétrica,
  /// «Por internet» abajo a la derecha.
  List<Widget> _bottomTags(Room? room) {
    final internet =
        room?.internetId != null || participants.any((p) => p.remote);
    return [
      if (room?.note case final note?)
        Positioned(left: 18, bottom: 4, child: RoomNoteChip(note: note)),
      if (internet)
        const Positioned(right: 18, bottom: 4, child: InternetRoomTag()),
    ];
  }

  /// Avisos sobre la malla: ubicación compartida, red de la frecu, cambio
  /// de anfitrión, micrófono y eco.
  Widget _notices(WidgetRef ref) => Column(
    mainAxisSize: MainAxisSize.min,
    spacing: 8,
    children: [
      // Recuerda que se comparte la ubicación, sin tapar la malla.
      const Align(alignment: Alignment.centerLeft, child: SharingLocationTag()),
      const RoomNetworkNotice(),
      HandoverNotice(onInvite: onInvite, colorOf: colorOf),
      if (micUnavailable) _micNotice(ref),
      EchoNotice(
        visible:
            voice.talkMode == TalkMode.openMic &&
            voice.audioRoute == AudioRoute.speaker,
      ),
    ],
  );

  /// Aviso de micrófono no disponible, con acceso a los ajustes.
  Widget _micNotice(WidgetRef ref) {
    final copy = t.room.talk.mic;
    return FrBanner.drawn(
      key: const Key('mic_notice'),
      icon: FrIcons.micOff,
      tone: FrBannerTone.alert,
      title: copy.title,
      message: copy.message,
      actionLabel: copy.settings,
      onAction: () => unawaited(
        ref.read(voiceNotifierProvider.notifier).openMicrophoneSettings(),
      ),
      floating: true,
      dismissLabel: copy.dismiss,
      onDismiss: onDismissMic,
    );
  }
}
