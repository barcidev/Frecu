import 'dart:io';

import 'package:frecu/core/constants/ads_config.dart';
import 'package:frecu/features/ads/data/repositories/ads_repository_impl.dart';
import 'package:frecu/features/ads/domain/repositories/ads_repository.dart';
import 'package:frecu/features/ads/domain/usecases/interstitial_policy.dart';
import 'package:frecu/features/pro/presentation/providers/pro_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'ads_provider.g.dart';

/// Lo más que espera «Abrir frecu» a que cargue el video: sin él a tiempo,
/// la frecu abre igual.
const Duration interstitialTimeout = Duration(seconds: 3);

/// Repositorio de anuncios: AdMob en Android e iOS; fuera de ellos (y en las
/// pruebas) no hay anuncios.
@Riverpod(keepAlive: true)
AdsRepository adsRepository(Ref ref) {
  if (!Platform.isAndroid && !Platform.isIOS) return const NoAdsRepository();
  final config = AdsConfig.forPlatform(android: Platform.isAndroid);
  if (!config.isEnabled) return const NoAdsRepository();
  return AdsRepositoryImpl(
    config: config,
    preferences: SharedPreferencesAsync(),
    ios: Platform.isIOS,
  );
}

/// Si hay que mostrar anuncios: no con Pro.
@Riverpod(keepAlive: true)
bool showsAds(Ref ref) => !ref.watch(isProProvider);

/// Si Ajustes debe ofrecer cambiar el consentimiento de anuncios: solo con
/// anuncios y donde la ley lo exige.
@riverpod
Future<bool> adsPrivacyOptionsRequired(Ref ref) async {
  if (!ref.watch(showsAdsProvider)) return false;
  return ref.watch(adsRepositoryProvider).privacyOptionsRequired();
}

/// Antes de abrir una frecu: si la regla lo deja, muestra el video y espera
/// a que se cierre. Nunca falla ni espera más de [interstitialTimeout] a que
/// cargue.
@riverpod
Future<void> Function() beforeOpeningRoom(Ref ref) {
  final ads = ref.watch(adsRepositoryProvider);
  final pro = ref.watch(isProProvider);
  final clock = ref.watch(proClockProvider);
  return () async {
    final allowed = const InterstitialPolicy().allows(
      pro: pro,
      now: clock(),
      lastShownAt: await ads.lastInterstitialAt(),
    );
    if (!allowed) return;
    await ads.showInterstitial(timeout: interstitialTimeout);
  };
}
