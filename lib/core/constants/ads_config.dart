import 'package:flutter/foundation.dart';

/// Bloques de anuncios de AdMob.
///
/// En release van los bloques reales de Frecu en AdMob ([releaseAndroid] y
/// [releaseIos]); `--dart-define=FRECU_ADMOB_BANNER=ca-app-pub-…/…` y
/// `--dart-define=FRECU_ADMOB_INTERSTITIAL=ca-app-pub-…/…` los reemplazan en
/// una compilación. En debug y profile siempre van los de prueba de Google,
/// para no generar clics inválidos: nunca se publica con los de prueba.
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
    final real = android ? releaseAndroid : releaseIos;
    return AdsConfig(
      banner: _bannerOverride.isEmpty ? real.banner : _bannerOverride,
      interstitial: _interstitialOverride.isEmpty
          ? real.interstitial
          : _interstitialOverride,
    );
  }

  static const _bannerOverride = String.fromEnvironment('FRECU_ADMOB_BANNER');
  static const _interstitialOverride = String.fromEnvironment(
    'FRECU_ADMOB_INTERSTITIAL',
  );

  /// Bloques reales de Frecu (Android) en AdMob.
  static const AdsConfig releaseAndroid = AdsConfig(
    banner: 'ca-app-pub-1509452689868973/6598648924',
    interstitial: 'ca-app-pub-1509452689868973/5285567256',
  );

  /// Bloques reales de Frecu (iOS) en AdMob.
  static const AdsConfig releaseIos = AdsConfig(
    banner: 'ca-app-pub-1509452689868973/2930866658',
    interstitial: 'ca-app-pub-1509452689868973/1074859501',
  );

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
