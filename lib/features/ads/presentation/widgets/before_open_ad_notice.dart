import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frecu/app/router/app_router.gr.dart';
import 'package:frecu/core/design/fr_theme.dart';
import 'package:frecu/core/design/icons/fr_icon.dart';
import 'package:frecu/core/design/icons/fr_icons.dart';
import 'package:frecu/features/ads/presentation/providers/ads_provider.dart';
import 'package:frecu/i18n/strings.g.dart';

/// Línea sobre «Abrir frecu» en la versión gratis (`.ad-note` del
/// prototipo): avisa del video corto y lleva a Pro para quitarlo. Sin video
/// configurado o con Pro no se muestra.
class BeforeOpenAdNotice extends ConsumerWidget {
  /// Crea el aviso.
  const BeforeOpenAdNotice({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shows =
        ref.watch(showsAdsProvider) &&
        ref.watch(adsRepositoryProvider).hasInterstitial;
    if (!shows) return const SizedBox.shrink();
    final fr = context.fr;
    final style = fr.type.bodyS.copyWith(color: fr.colors.tx3);
    return Padding(
      key: const Key('before_open_ad_notice'),
      padding: const EdgeInsets.only(bottom: 10),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 6,
        children: [
          FrIcon(FrIcons.play, size: 12, color: fr.colors.tx3),
          Text(t.ads.beforeOpen, style: style),
          Text('·', style: style),
          GestureDetector(
            onTap: () => unawaited(context.router.push(const ProRoute())),
            child: Text(
              t.ads.removeWithPro,
              style: style.copyWith(
                color: fr.colors.signalFg,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
