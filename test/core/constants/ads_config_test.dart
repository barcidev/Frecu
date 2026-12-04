// Bloques de AdMob por compilación: de prueba fuera de release y los reales
// de Frecu en release, cada sistema con los suyos.
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/core/constants/ads_config.dart';

void main() {
  test('fuera de release van los bloques de prueba de Google', () {
    for (final android in [true, false]) {
      final config = AdsConfig.forPlatform(android: android);
      expect(config.banner, startsWith('ca-app-pub-3940256099942544/'));
      expect(config.interstitial, startsWith('ca-app-pub-3940256099942544/'));
    }
  });

  test('en release cada sistema usa sus bloques reales de Frecu', () {
    final android = AdsConfig.forPlatform(android: true, releaseMode: true);
    final ios = AdsConfig.forPlatform(android: false, releaseMode: true);

    expect(android.banner, AdsConfig.releaseAndroid.banner);
    expect(android.interstitial, AdsConfig.releaseAndroid.interstitial);
    expect(ios.banner, AdsConfig.releaseIos.banner);
    expect(ios.interstitial, AdsConfig.releaseIos.interstitial);
    expect(android.banner, isNot(ios.banner));
    for (final id in [
      android.banner,
      android.interstitial,
      ios.banner,
      ios.interstitial,
    ]) {
      expect(id, startsWith('ca-app-pub-1509452689868973/'));
    }
  });
}
