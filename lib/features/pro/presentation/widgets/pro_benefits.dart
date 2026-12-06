import 'package:flutter/widgets.dart';
import 'package:frecu/core/design/fr_theme.dart';
import 'package:frecu/core/design/icons/fr_icon.dart';
import 'package:frecu/core/design/icons/fr_icon_data.dart';
import 'package:frecu/core/design/icons/fr_icons.dart';
import 'package:frecu/i18n/strings.g.dart';

/// Lo que da Frecu Pro (`.pro-ben` del prototipo): sin anuncios y audio
/// compartido sin límite. Solo lo que ya existe: las tiendas no aceptan
/// anunciar beneficios futuros de una suscripción.
class ProBenefits extends StatelessWidget {
  /// Crea la lista.
  const ProBenefits({super.key});

  @override
  Widget build(BuildContext context) {
    final copy = t.pro;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Benefit(
          icon: FrIcons.noAd,
          title: copy.noAdsTitle,
          body: copy.noAdsBody,
        ),
        const SizedBox(height: 12),
        _Benefit(
          icon: FrIcons.music,
          title: copy.audioTitle,
          body: copy.audioBody,
        ),
      ],
    );
  }
}

class _Benefit extends StatelessWidget {
  const _Benefit({required this.icon, required this.title, required this.body});

  final FrIconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final fr = context.fr;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: FrIcon(icon, size: 18, color: fr.colors.signalFg),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: fr.type.body.copyWith(
                  color: fr.colors.tx1,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(body, style: fr.type.bodyS.copyWith(color: fr.colors.tx2)),
            ],
          ),
        ),
      ],
    );
  }
}
