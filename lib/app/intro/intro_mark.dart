import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:frecu/core/design/fr_theme.dart';
import 'package:frecu/core/design/tokens/fr_type.dart';
import 'package:frecu/i18n/strings.g.dart';

/// Avance de 0 a 1 entre [from] y [to] segundos, con [curve].
class IntroKeyframe extends Animatable<double> {
  /// Crea el tramo de [from] a [to] segundos con [curve].
  const IntroKeyframe(this.from, this.to, this.curve);

  /// Segundo en que empieza.
  final double from;

  /// Segundo en que termina.
  final double to;

  /// Curva del tramo.
  final Curve curve;

  @override
  double transform(double t) =>
      curve.transform(((t - from) / (to - from)).clamp(0.0, 1.0));
}

/// «frecu» y «Voz de grupo. Sin internet.», que suben 14 px y se enfocan
/// con [progress]; solo se reconstruye cuando ese avance cambia.
class IntroMark extends StatefulWidget {
  /// Crea la marca con su avance [progress].
  const IntroMark({required this.progress, super.key});

  /// Avance de 0 a 1.
  final Animation<double> progress;

  @override
  State<IntroMark> createState() => _IntroMarkState();
}

class _IntroMarkState extends State<IntroMark> {
  late double _progress = widget.progress.value;

  @override
  void initState() {
    super.initState();
    widget.progress.addListener(_onTick);
  }

  @override
  void didUpdateWidget(IntroMark oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.progress == widget.progress) return;
    oldWidget.progress.removeListener(_onTick);
    widget.progress.addListener(_onTick);
    _progress = widget.progress.value;
  }

  @override
  void dispose() {
    widget.progress.removeListener(_onTick);
    super.dispose();
  }

  void _onTick() {
    final progress = widget.progress.value;
    if (progress != _progress) setState(() => _progress = progress);
  }

  @override
  Widget build(BuildContext context) {
    final fr = context.fr;
    final progress = _progress;
    final blur = 8 * (1 - progress);
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          t.splash.title,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: FrFonts.ui,
            fontSize: 46,
            height: 1,
            letterSpacing: -1.84,
            fontWeight: const FontWeight(790),
            fontVariations: const [
              FontVariation.weight(790),
              FontVariation.width(125),
            ],
            color: fr.colors.tx1,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          t.splash.tagline,
          textAlign: TextAlign.center,
          style: fr.type.body.copyWith(height: 1, color: fr.colors.tx2),
        ),
      ],
    );
    return Opacity(
      opacity: progress,
      child: Transform.translate(
        offset: Offset(0, 14 * (1 - progress)),
        child: blur > 0.01
            ? ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
                child: content,
              )
            : content,
      ),
    );
  }
}

/// Pie: versión, «Red local» y «Malla P2P» separados por puntos.
class IntroFoot extends StatelessWidget {
  /// Crea el pie con la [version] de la app.
  const IntroFoot({
    required this.version,
    required this.style,
    required this.color,
    super.key,
  });

  /// Versión de la app; sin ella, no se muestra.
  final String? version;

  /// Estilo del texto.
  final TextStyle style;

  /// Color del texto.
  final Color color;

  @override
  Widget build(BuildContext context) {
    final version = this.version;
    final items = [
      if (version != null) t.splash.version(version: version),
      t.splash.localNetwork,
      t.splash.mesh,
    ];
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 18,
      children: [
        for (final (i, item) in items.indexed) ...[
          if (i > 0) Text('·', style: style.copyWith(color: color)),
          Text(item.toUpperCase(), style: style.copyWith(color: color)),
        ],
      ],
    );
  }
}
