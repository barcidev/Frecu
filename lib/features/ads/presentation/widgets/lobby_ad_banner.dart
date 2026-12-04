import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frecu/core/logging/app_logger.dart';
import 'package:frecu/features/ads/presentation/providers/ads_provider.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Banner adaptable de AdMob al pie del inicio (`.ad-bn` del prototipo),
/// solo en la versión gratis. Mientras no carga (sin internet, sin
/// consentimiento o con Pro) no ocupa nada.
class LobbyAdBanner extends ConsumerStatefulWidget {
  /// Crea el banner.
  const LobbyAdBanner({super.key});

  @override
  ConsumerState<LobbyAdBanner> createState() => _LobbyAdBannerState();
}

class _LobbyAdBannerState extends ConsumerState<LobbyAdBanner> {
  BannerAd? _ad;
  bool _requested = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_requested || !ref.read(showsAdsProvider)) return;
    _requested = true;
    // El ancho del dock: la pantalla menos sus márgenes de 20.
    final width = MediaQuery.sizeOf(context).width.truncate() - 40;
    final orientation = MediaQuery.orientationOf(context);
    unawaited(_load(width, orientation));
  }

  Future<void> _load(int width, Orientation orientation) async {
    final ads = ref.read(adsRepositoryProvider);
    final unitId = ads.bannerUnitId;
    if (unitId == null || !await ads.prepare() || !mounted) return;
    try {
      final size =
          await AdSize.getLargeAnchoredAdaptiveBannerAdSizeWithOrientation(
            orientation,
            width,
          );
      if (size == null || !mounted) return;
      final ad = BannerAd(
        adUnitId: unitId,
        size: size,
        request: const AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (ad) {
            if (mounted) {
              setState(() => _ad = ad as BannerAd);
            } else {
              unawaited(ad.dispose());
            }
          },
          onAdFailedToLoad: (ad, error) {
            AppLogger.w('Banner failed to load: ${error.message}');
            unawaited(ad.dispose());
          },
        ),
      );
      await ad.load();
    } on Object catch (e, st) {
      AppLogger.w('Banner failed to load', e, st);
    }
  }

  @override
  void dispose() {
    unawaited(_ad?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    // Al pasar a Pro desaparece al momento.
    if (ad == null || !ref.watch(showsAdsProvider)) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Center(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            key: const Key('lobby_ad_banner'),
            width: ad.size.width.toDouble(),
            height: ad.size.height.toDouble(),
            child: AdWidget(ad: ad),
          ),
        ),
      ),
    );
  }
}
