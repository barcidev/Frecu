import 'package:flutter/material.dart';
import 'package:frecu/core/design/fr_theme.dart';

/// Caja de la franja (`.sa-strip`): radio 18, alto mínimo 56, `bg1` con
/// borde `line2`; la propia ([mine]) con el lavado y el borde de la señal.
class SharedAudioStripSurface extends StatelessWidget {
  /// Crea la caja con [children] en fila.
  const SharedAudioStripSurface({
    required this.mine,
    required this.children,
    super.key,
  });

  /// La franja es la propia.
  final bool mine;

  /// Contenido de la fila.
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
class SharedAudioStripText extends StatelessWidget {
  /// Crea el texto con [title] y, debajo, [below].
  const SharedAudioStripText({
    required this.title,
    required this.below,
    this.dim = false,
    super.key,
  });

  /// Título de la franja.
  final String title;

  /// Línea de abajo.
  final Widget below;

  /// Título apagado (`tx3`).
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
