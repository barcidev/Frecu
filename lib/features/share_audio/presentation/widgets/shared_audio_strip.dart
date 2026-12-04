import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frecu/core/design/fr_theme.dart';
import 'package:frecu/core/design/icons/fr_icons.dart';
import 'package:frecu/core/design/motion/fr_noise.dart';
import 'package:frecu/core/design/motion/reduced_motion.dart';
import 'package:frecu/core/design/widgets/fr_button.dart';
import 'package:frecu/core/design/widgets/fr_icon_button.dart';
import 'package:frecu/core/design/widgets/signal_signature.dart';
import 'package:frecu/features/share_audio/presentation/providers/share_audio_provider.dart';
import 'package:frecu/features/share_audio/presentation/widgets/shared_audio_clock.dart';
import 'package:frecu/i18n/strings.g.dart';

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

/// Caja de la franja (`.sa-strip`): radio 18, alto mínimo 56, `bg1` con
/// borde `line2`; la propia ([mine]) con el lavado y el borde de la señal.
class _StripSurface extends StatelessWidget {
  const _StripSurface({required this.mine, required this.children});

  final bool mine;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.fr.colors;
    final radius = BorderRadius.circular(18);
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 18, 14, 8),
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      constraints: const BoxConstraints(minHeight: 56),
      decoration: BoxDecoration(
        color: mine
            ? Color.alphaBlend(c.signal.withValues(alpha: 0.07), c.bg1)
            : c.bg1,
        borderRadius: radius,
        border: Border.all(
          color: mine ? c.signal.withValues(alpha: 0.4) : c.line2,
        ),
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: radius,
        border: Border(top: BorderSide(color: c.spec)),
      ),
      child: Row(spacing: 12, children: children),
    );
  }
}

/// Título y línea de abajo de una franja (`.sa-txt`).
class _StripText extends StatelessWidget {
  const _StripText({
    required this.title,
    required this.below,
    this.dim = false,
  });

  final String title;
  final Widget below;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    final fr = context.fr;
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: fr.type.body.copyWith(
              fontSize: 14.5,
              height: 1.15,
              color: dim ? fr.colors.tx3 : fr.colors.tx1,
              fontWeight: const FontWeight(620),
              fontVariations: const [
                FontVariation.weight(620),
                FontVariation.width(104),
              ],
            ),
          ),
          below,
        ],
      ),
    );
  }
}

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
    return _StripSurface(
      mine: true,
      children: [
        _LevelBars(
          key: const Key('shared_audio_level'),
          level: levels,
          ducked: ducked,
        ),
        _StripText(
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

/// Franja de quien escucha (`stripTheirs`): firma de quien comparte,
/// «Audio de» y su nombre, deslizador de volumen y silenciar.
class PeerSharedAudioStrip extends StatelessWidget {
  /// Crea la franja ajena.
  const PeerSharedAudioStrip({
    required this.name,
    required this.color,
    required this.volume,
    required this.muted,
    required this.onVolume,
    required this.onToggleMute,
    this.ducked = false,
    super.key,
  });

  /// Nombre de quien comparte.
  final String name;

  /// Color de su firma.
  final Color color;

  /// Volumen que marca el deslizador (0 si está silenciado).
  final double volume;

  /// El audio está silenciado en este teléfono.
  final bool muted;

  /// Alguien habla y el audio compartido baja.
  final bool ducked;

  /// Fija el volumen.
  final ValueChanged<double> onVolume;

  /// Silencia o activa el audio.
  final VoidCallback onToggleMute;

  @override
  Widget build(BuildContext context) {
    final copy = t.shareAudio.strip;
    return _StripSurface(
      mine: false,
      children: [
        SignalSignature(
          name: name,
          size: 30,
          color: color,
          mode: muted ? SignatureMode.idle : SignatureMode.speak,
          levelOf: muted ? null : (s) => frVoice(s) * (ducked ? 0.2 : 0.55),
        ),
        _StripText(
          title: copy.theirs(name: name),
          dim: muted,
          below: _VolumeSlider(
            label: copy.volume(name: name),
            value: volume,
            color: color,
            dim: ducked,
            onChanged: onVolume,
          ),
        ),
        FrIconButton.drawn(
          key: const Key('shared_audio_mute'),
          icon: muted ? FrIcons.volOff : FrIcons.speaker,
          semanticLabel: muted ? copy.unmute : copy.mute,
          variant: muted
              ? FrIconButtonVariant.muted
              : FrIconButtonVariant.filled,
          compact: true,
          onPressed: onToggleMute,
        ),
      ],
    );
  }
}

/// Deslizador del volumen (`.sa-vol`): pista de 4 px en `line2`, relleno del
/// color de quien comparte (al 50 % mientras baja) y perilla de 14 px en
/// `tx1`.
class _VolumeSlider extends StatelessWidget {
  const _VolumeSlider({
    required this.label,
    required this.value,
    required this.color,
    required this.dim,
    required this.onChanged,
  });

  final String label;
  final double value;
  final Color color;
  final bool dim;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.fr.colors;
    return SizedBox(
      height: 14,
      child: SliderTheme(
        data: SliderThemeData(
          trackHeight: 4,
          activeTrackColor: dim ? color.withValues(alpha: 0.5) : color,
          inactiveTrackColor: c.line2,
          thumbColor: c.tx1,
          overlayShape: SliderComponentShape.noOverlay,
          thumbShape: const RoundSliderThumbShape(
            enabledThumbRadius: 7,
            elevation: 2,
          ),
          trackShape: const RoundedRectSliderTrackShape(),
          padding: EdgeInsets.zero,
        ),
        child: Semantics(
          label: label,
          child: Slider(value: value.clamp(0.0, 1.0), onChanged: onChanged),
        ),
      ),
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
