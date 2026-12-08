import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:frecu/core/design/fr_theme.dart';
import 'package:frecu/core/design/icons/fr_icons.dart';
import 'package:frecu/core/design/motion/reduced_motion.dart';
import 'package:frecu/core/design/widgets/fr_button.dart';
import 'package:frecu/features/share_audio/presentation/widgets/shared_audio_clock.dart';
import 'package:frecu/features/share_audio/presentation/widgets/shared_audio_strip_surface.dart';
import 'package:frecu/i18n/strings.g.dart';

/// Franja de quien comparte (`stripMine`): barras con su [level],
/// «Compartes el audio», «mm:ss · N personas» (o «Baja mientras alguien
/// habla» con [ducked]) y «Detener».
class OwnSharedAudioStrip extends StatelessWidget {
  /// Crea la franja propia.
  const OwnSharedAudioStrip({
    required this.levels,
    required this.startedAt,
    required this.listeners,
    required this.onStop,
    this.endsAt,
    this.ducked = false,
    this.now,
    super.key,
  });

  /// Cuándo se acaba el tiempo gratis de la frecu; nulo, sin límite (el
  /// anfitrión tiene Pro). Con él, en lugar del reloj va la cuenta atrás.
  final DateTime? endsAt;

  /// Nivel de la captura (0..1): lo escucha solo el medidor, que se repinta
  /// sin reconstruir la franja.
  final ValueListenable<double> levels;

  /// Nivel actual de la captura (0..1).
  double get level => levels.value;

  /// Cuándo empezó a compartir.
  final DateTime startedAt;

  /// Personas que lo oyen.
  final int listeners;

  /// Alguien habla y el audio compartido baja.
  final bool ducked;

  /// Deja de compartir.
  final VoidCallback onStop;

  /// Hora actual del reloj; por defecto `DateTime.now`.
  final DateTime Function()? now;

  @override
  Widget build(BuildContext context) {
    final fr = context.fr;
    final copy = t.shareAudio.strip;
    final style = fr.type.labelS.copyWith(color: fr.colors.tx3);
    return SharedAudioStripSurface(
      mine: true,
      children: [
        _LevelBars(
          key: const Key('shared_audio_level'),
          level: levels,
          ducked: ducked,
        ),
        SharedAudioStripText(
          title: copy.mine,
          below: ducked
              ? Text(copy.ducked, style: style)
              : endsAt != null
              ? SharedAudioCountdown(
                  key: const Key('shared_audio_countdown'),
                  endsAt: endsAt!,
                  now: now,
                  builder: (context, left, {required warning}) => Text(
                    warning
                        ? copy.freeLow(time: left)
                        : copy.freeLeft(time: left),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: warning
                        ? style.copyWith(color: fr.colors.warnFg)
                        : style,
                  ),
                )
              : SharedAudioClock(
                  startedAt: startedAt,
                  now: now,
                  builder: (context, time) => Text(
                    listeners == 1
                        ? copy.mineOne(time: time)
                        : copy.mineMany(time: time, count: listeners),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: style,
                  ),
                ),
        ),
        FrButton.drawn(
          key: const Key('shared_audio_stop'),
          label: t.shareAudio.stop,
          icon: FrIcons.stop,
          variant: FrButtonVariant.secondary,
          size: FrButtonSize.small,
          onPressed: onStop,
        ),
      ],
    );
  }
}

/// Barras del nivel de quien comparte (`.sa-eq`): 18 barras en 46 × 28 px
/// en la señal, que suben con [level]; con [ducked] quedan bajas y al 50 %.
///
/// Un nivel nuevo solo las repinta, detrás de su `RepaintBoundary`.
class _LevelBars extends StatelessWidget {
  const _LevelBars({required this.level, required this.ducked, super.key});

  final ValueListenable<double> level;
  final bool ducked;

  @override
  Widget build(BuildContext context) {
    final color = context.fr.colors.signalFg;
    return SizedBox(
      width: 46,
      height: 28,
      child: RepaintBoundary(
        child: FrLoop(
          builder: (context, seconds) => CustomPaint(
            painter: _LevelBarsPainter(
              seconds: seconds,
              level: level,
              ducked: ducked,
              color: ducked ? color.withValues(alpha: 0.5) : color,
            ),
          ),
        ),
      ),
    );
  }
}

class _LevelBarsPainter extends CustomPainter {
  _LevelBarsPainter({
    required this.seconds,
    required this.level,
    required this.ducked,
    required this.color,
  }) : super(repaint: Listenable.merge([seconds, level]));

  static const int _bars = 18;
  static const double _gap = 2;

  final ValueListenable<double> seconds;
  final ValueListenable<double> level;
  final bool ducked;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final width = (size.width - _gap * (_bars - 1)) / _bars;
    final paint = Paint()..color = color;
    final t = seconds.value;
    final (low, high) = ducked ? (0.08, 0.35) : (0.15, 1.0);
    final energy = level.value.clamp(0.0, 1.0);
    for (var i = 0; i < _bars; i++) {
      // Cada barra oscila con su propio desfase (`--d` del prototipo).
      final phase = ((i * 97) % 700) / 700 * 2 * math.pi;
      final wave = 0.5 + 0.5 * math.sin(t * 2 * math.pi / 1.8 + phase);
      final scale = low + (high - low) * wave * energy;
      final height = size.height * scale.clamp(low, high);
      final x = i * (width + _gap);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, (size.height - height) / 2, width, height),
          const Radius.circular(2),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_LevelBarsPainter old) =>
      old.level != level || old.ducked != ducked || old.color != color;
}
