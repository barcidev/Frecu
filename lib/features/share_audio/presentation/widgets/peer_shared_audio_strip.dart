import 'package:flutter/material.dart';
import 'package:frecu/core/design/fr_theme.dart';
import 'package:frecu/core/design/icons/fr_icons.dart';
import 'package:frecu/core/design/motion/fr_noise.dart';
import 'package:frecu/core/design/widgets/fr_icon_button.dart';
import 'package:frecu/core/design/widgets/signal_signature.dart';
import 'package:frecu/features/share_audio/presentation/widgets/shared_audio_strip_surface.dart';
import 'package:frecu/i18n/strings.g.dart';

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
    return SharedAudioStripSurface(
      mine: false,
      children: [
        SignalSignature(
          name: name,
          size: 30,
          color: color,
          mode: muted ? SignatureMode.idle : SignatureMode.speak,
          levelOf: muted ? null : (s) => frVoice(s) * (ducked ? 0.2 : 0.55),
        ),
        SharedAudioStripText(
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
