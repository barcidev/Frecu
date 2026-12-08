import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frecu/core/design/fr_theme.dart';
import 'package:frecu/core/design/icons/fr_icon.dart';
import 'package:frecu/core/design/icons/fr_icons.dart';
import 'package:frecu/core/design/widgets/fr_segmented.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/room/domain/entities/talk_mode.dart';
import 'package:frecu/features/room/presentation/providers/voice_provider.dart';
import 'package:frecu/features/room/presentation/widgets/audio_route_pill.dart';
import 'package:frecu/features/room/presentation/widgets/ptt_core.dart';
import 'package:frecu/features/room/presentation/widgets/room_mesh_scene.dart';
import 'package:frecu/features/room/presentation/widgets/room_talk.dart';
import 'package:frecu/i18n/strings.g.dart';

export 'package:frecu/features/room/presentation/widgets/audio_route_pill.dart';

/// Controles de voz de la frecu activa (`.ctrls` y `pttZone` del
/// prototipo): la pastilla de ruta, el selector PTT | Abierto y el núcleo
/// PTT.
class MicControlSection extends ConsumerWidget {
  /// Crea los controles con el estado de voz y el de habla; [onRoute] abre
  /// la hoja de ruta de audio y [compact] achica el núcleo.
  const MicControlSection({
    required this.voiceState,
    required this.talk,
    required this.onRoute,
    this.compact = false,
    this.micUnavailable = false,
    this.onTransmit,
    super.key,
  });

  /// Estado reactivo de voz y audio.
  final VoiceState voiceState;

  /// Estado de habla de la frecu.
  final RoomTalk talk;

  /// Abre la hoja de ruta de audio.
  final VoidCallback onRoute;

  /// Con la franja del audio compartido, el núcleo ocupa y se ve al 76 %
  /// (`.sa-compact .ptt` del prototipo) para que todo quepa.
  final bool compact;

  /// El micrófono no está disponible: el núcleo no se ve al aire.
  final bool micUnavailable;

  /// Recibe el resultado de cada intento de abrir el micrófono.
  final ValueChanged<Result<void>>? onTransmit;

  /// Escala del núcleo compacto.
  static const double compactScale = 0.76;

  /// Ancho máximo del selector (`.ctrls .seg`).
  static const double _selectorWidth = 204;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final voice = ref.read(voiceNotifierProvider.notifier);
    final speaker = talk.speaker;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 52,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                AudioRoutePill(
                  key: const Key('audio_route_button'),
                  route: voiceState.audioRoute,
                  deviceName: voiceState.bluetoothName,
                  active: speaker != null,
                  onPressed: onRoute,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: _selectorWidth,
                      ),
                      child: _modeSelector(voice),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        // Siempre el mismo árbol: el núcleo no pierde su estado al
        // compactarse.
        Align(
          heightFactor: compact ? compactScale : 1,
          child: Transform.scale(
            scale: compact ? compactScale : 1,
            child: _core(voice),
          ),
        ),
      ],
    );
  }

  /// Núcleo PTT; solo él se reconstruye con el reloj y los niveles de voz.
  Widget _core(VoiceNotifier voice) {
    final speaker = talk.speaker;
    return Consumer(
      builder: (context, ref, _) => PttCore(
        phase: talk.pttPhase(),
        onAirFor: ref.watch(onAirClockProvider) ?? Duration.zero,
        level: ref.watch(localVoiceLevelProvider).value ?? 0,
        speakerName: speaker?.name,
        speakerColor: speaker == null
            ? null
            : meshNodeColor(context.fr.colors, speaker),
        speakerLevel:
            ref.watch(peerVoiceLevelsProvider).value?[speaker?.id] ?? 0,
        idleHint: talk.silence?.hint,
        blocked: micUnavailable,
        onStart: () => _report(voice.startTalking()),
        onStop: voice.stopTalking,
        onToggle: () {
          final opening = !voiceState.isTalking;
          final toggled = voice.toggleMicrophone();
          if (opening) _report(toggled);
        },
      ),
    );
  }

  /// Entrega a [onTransmit] el resultado de abrir el micrófono.
  void _report(Future<Result<void>> opening) {
    final report = onTransmit;
    if (report == null) return;
    unawaited(opening.then(report));
  }

  void _chooseTalkMode(VoiceNotifier voice, TalkMode mode) {
    final chosen = voice.chooseTalkMode(mode);
    if (mode == TalkMode.openMic) _report(chosen);
  }

  Widget _modeSelector(VoiceNotifier voice) => FrSegmented<TalkMode>(
    value: voiceState.talkMode,
    onChanged: talk.enabled ? (mode) => _chooseTalkMode(voice, mode) : null,
    segments: [
      FrSegment(
        value: TalkMode.pushToTalk,
        label: t.room.talk.modePtt,
        icon: const FrIcon(FrIcons.walkie, key: Key('mode_ptt')),
      ),
      FrSegment(
        value: TalkMode.openMic,
        label: t.room.talk.modeOpen,
        icon: const FrIcon(FrIcons.openMic, key: Key('mode_open_mic')),
      ),
    ],
  );
}
