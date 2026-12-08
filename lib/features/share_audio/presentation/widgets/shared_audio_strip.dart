import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frecu/features/share_audio/presentation/providers/share_audio_provider.dart';
import 'package:frecu/features/share_audio/presentation/widgets/own_shared_audio_strip.dart';
import 'package:frecu/features/share_audio/presentation/widgets/peer_shared_audio_strip.dart';

export 'package:frecu/features/share_audio/presentation/widgets/own_shared_audio_strip.dart';
export 'package:frecu/features/share_audio/presentation/widgets/peer_shared_audio_strip.dart';

/// Franja del audio compartido entre la malla y los controles: la propia si
/// este teléfono comparte, la ajena si comparte otra persona y nada si nadie
/// comparte.
///
/// Vigila solo lo que pinta cada franja; el nivel, que llega 10 veces por
/// segundo, lo escucha solo el medidor de la propia, sin reconstruirla.
class SharedAudioStrip extends ConsumerStatefulWidget {
  /// Crea la franja; [nameOf] y [colorOf] dan el nombre y el color de la
  /// firma de quien comparte, como en la malla.
  const SharedAudioStrip({
    required this.nameOf,
    required this.colorOf,
    this.ducked = false,
    this.now,
    super.key,
  });

  /// Nombre de una persona por su id.
  final String Function(String peerId) nameOf;

  /// Color de la firma de una persona por su id.
  final Color Function(String peerId) colorOf;

  /// Alguien habla y el audio compartido baja.
  final bool ducked;

  /// Hora actual del reloj; por defecto `DateTime.now`.
  final DateTime Function()? now;

  @override
  ConsumerState<SharedAudioStrip> createState() => _SharedAudioStripState();
}

class _SharedAudioStripState extends ConsumerState<SharedAudioStrip> {
  /// Nivel de la captura propia; solo lo escucha el medidor.
  final ValueNotifier<double> _level = ValueNotifier<double>(0);

  @override
  void initState() {
    super.initState();
    ref.listenManual<double>(
      sharedAudioProvider.select((s) => s.level),
      (_, level) => _level.value = level,
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    _level.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final share = ref.watch(sharedAudioProvider.select((s) => s.share));
    if (share == null) return const SizedBox.shrink();
    final notifier = ref.read(sharedAudioProvider.notifier);
    if (share.mine) {
      return OwnSharedAudioStrip(
        levels: _level,
        startedAt: share.startedAt,
        endsAt: share.endsAt,
        listeners: ref.watch(sharedAudioProvider.select((s) => s.listeners)),
        ducked: widget.ducked,
        now: widget.now,
        onStop: () => unawaited(notifier.stop()),
      );
    }
    final (:volume, :muted) = ref.watch(
      sharedAudioProvider.select(
        (s) => (volume: s.shownVolume, muted: s.muted),
      ),
    );
    return PeerSharedAudioStrip(
      name: widget.nameOf(share.sharerId),
      color: widget.colorOf(share.sharerId),
      volume: volume,
      muted: muted,
      ducked: widget.ducked,
      onVolume: (volume) => unawaited(notifier.setVolume(volume)),
      onToggleMute: () => unawaited(notifier.toggleMuted()),
    );
  }
}
