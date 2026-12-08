import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frecu/features/room/presentation/providers/host_silence_provider.dart';
import 'package:frecu/features/room/presentation/providers/reconnect_countdown_provider.dart';
import 'package:frecu/features/room/presentation/providers/voice_provider.dart';
import 'package:frecu/features/room/presentation/widgets/room_talk.dart';
import 'package:frecu/features/share_audio/presentation/providers/share_audio_provider.dart';
import 'package:frecu/features/share_audio/presentation/widgets/shared_audio_clock.dart';

/// Isla de estado de la frecu activa; solo ella se reconstruye con el reloj
/// al aire y la cuenta atrás de la reconexión.
class RoomLiveIsland extends ConsumerWidget {
  /// Crea la isla de [talk] con el aviso pasajero [event].
  const RoomLiveIsland({
    required this.talk,
    required this.event,
    required this.nameOf,
    required this.colorOf,
    super.key,
  });

  /// Estado de habla de la frecu.
  final RoomTalk talk;

  /// Aviso pasajero de la isla, si lo hay.
  final RoomIslandEvent? event;

  /// Nombre de una persona de la frecu por su id.
  final String Function(String id) nameOf;

  /// Color de la firma de una persona de la frecu por su id.
  final Color Function(String id) colorOf;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final onAirFor = ref.watch(onAirClockProvider);
    final retryIn = ref.watch(reconnectCountdownProvider);
    final silentFor = ref.watch(hostSilenceClockProvider);
    Widget island([RoomIslandShare? share]) => RoomStatusIsland(
      talk: talk,
      onAirFor: onAirFor,
      event: event,
      retryIn: retryIn,
      silentFor: silentFor,
      share: share,
    );
    final share = ref.watch(sharedAudioProvider.select((audio) => audio.share));
    if (share == null) return island();
    if (!share.mine) {
      return island(
        RoomIslandShare.theirs(
          name: nameOf(share.sharerId),
          color: colorOf(share.sharerId),
        ),
      );
    }
    // El reloj del audio propio solo reconstruye la isla.
    return SharedAudioClock(
      startedAt: share.startedAt,
      builder: (context, time) => island(RoomIslandShare.mine(time: time)),
    );
  }
}
