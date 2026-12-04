import 'package:flutter/widgets.dart';
import 'package:frecu/core/design/fr_theme.dart';
import 'package:frecu/core/design/widgets/fr_pressable.dart';

/// Un plan a elegir (`.plan` del prototipo): radio, nombre, detalle y
/// precio; el elegido con el borde de la señal.
class ProPlanTile extends StatelessWidget {
  /// Crea el plan.
  const ProPlanTile({
    required this.title,
    required this.subtitle,
    required this.price,
    required this.selected,
    required this.onPressed,
    super.key,
  });

  /// Nombre del plan.
  final String title;

  /// Detalle debajo del nombre.
  final String subtitle;

  /// Precio de la tienda.
  final String price;

  /// Es el plan elegido.
  final bool selected;

  /// Lo elige.
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final fr = context.fr;
    final c = fr.colors;
    return Semantics(
      selected: selected,
      button: true,
      child: FrPressable(
        onPressed: onPressed,
        builder: (context, pressed, touch) => DecoratedBox(
          decoration: BoxDecoration(
            color: c.bg1,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? c.signal : c.line2,
              width: selected ? 2 : 1,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                _Radio(selected: selected),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: fr.type.body.copyWith(
                          color: c.tx1,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: fr.type.bodyS.copyWith(color: c.tx3),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text(price, style: fr.type.data.copyWith(color: c.tx1)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Radio extends StatelessWidget {
  const _Radio({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final c = context.fr.colors;
    return Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? c.signal : c.line2,
          width: selected ? 6 : 2,
        ),
      ),
    );
  }
}
