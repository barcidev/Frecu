import 'package:flutter/foundation.dart';

/// Bloques de anuncios de AdMob.
///
/// Los ids reales entran al compilar en release con
/// `--dart-define=FRECU_ADMOB_BANNER=ca-app-pub-…/…` y
/// `--dart-define=FRECU_ADMOB_INTERSTITIAL=ca-app-pub-…/…` (uno por sistema,
/// así que Android e iOS se compilan con los suyos). En debug y profile
/// siempre van los de prueba de Google, para no generar clics inválidos. En
/// release sin ids no hay anuncios: nunca se publica con los de prueba.
class AdsConfig {
  /// Crea la configuración con los ids de [banner] e [interstitial] (vacíos:
  /// sin ese anuncio).
  const AdsConfig({required this.banner, required this.interstitial});

  /// La configuración de esta compilación para Android ([android]) o iOS.
  factory AdsConfig.forPlatform({
    required bool android,
    bool releaseMode = kReleaseMode,
  }) {
    if (!releaseMode) return android ? testAndroid : testIos;
    return const AdsConfig(
      banner: String.fromEnvironment('FRECU_ADMOB_BANNER'),
      interstitial: String.fromEnvironment('FRECU_ADMOB_INTERSTITIAL'),
    );
  }

  /// Bloques de prueba de Google para Android.
  static const AdsConfig testAndroid = AdsConfig(
    banner: 'ca-app-pub-3940256099942544/9214589741',
    interstitial: 'ca-app-pub-3940256099942544/8691691433',
  );

  /// Bloques de prueba de Google para iOS.
  static const AdsConfig testIos = AdsConfig(
    banner: 'ca-app-pub-3940256099942544/2435281174',
    interstitial: 'ca-app-pub-3940256099942544/5135589807',
  );

  /// Id del banner adaptable; vacío, sin banner.
  final String banner;

  /// Id del video intersticial; vacío, sin video.
  final String interstitial;

  /// Si hay algún anuncio configurado.
  bool get isEnabled => banner.isNotEmpty || interstitial.isNotEmpty;
}
