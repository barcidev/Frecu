import 'dart:async';

import 'package:app_tracking_transparency/app_tracking_transparency.dart';
import 'package:frecu/core/constants/ads_config.dart';
import 'package:frecu/core/logging/app_logger.dart';
import 'package:frecu/features/ads/domain/repositories/ads_repository.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Anuncios con AdMob (`google_mobile_ads`).
///
/// Antes del primer anuncio pide el consentimiento con el formulario de
/// Google (UMP), que solo aparece donde la ley lo exige (Europa y Reino
/// Unido), y en iOS el permiso de rastreo (ATT). Cualquier fallo deja la app
/// sin anuncios, nunca bloqueada.
class AdsRepositoryImpl implements AdsRepository {
  /// Crea el repositorio con los bloques de la configuración; en iOS pide además el
  /// permiso de rastreo.
  AdsRepositoryImpl({
    required this._config,
    required this._preferences,
    required this._ios,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final AdsConfig _config;
  final SharedPreferencesAsync _preferences;
  final bool _ios;
  final DateTime Function() _clock;

  static const String _lastShownKey = 'ads.lastInterstitialAt';

  /// AdMob da por válido un video cargado una hora; pasado esto se descarta.
  static const Duration interstitialMaxAge = Duration(minutes: 55);

  /// Si el SDK no avisa que el video se cerró, la app sigue igual.
  static const Duration interstitialShowLimit = Duration(minutes: 2);

  Future<bool>? _prepared;
  InterstitialAd? _interstitial;
  DateTime? _interstitialLoadedAt;
  Completer<InterstitialAd?>? _loading;

  @override
  String? get bannerUnitId => _config.banner.isEmpty ? null : _config.banner;

  @override
  bool get hasInterstitial => _config.interstitial.isNotEmpty;

  @override
  Future<bool> prepare() => _prepared ??= _prepare().then((ready) {
    // Si falló (sin internet, por ejemplo), se vuelve a intentar la próxima
    // vez.
    if (!ready) _prepared = null;
    return ready;
  });

  Future<bool> _prepare() async {
    if (!_config.isEnabled) return false;
    try {
      await _requestConsent();
      if (!await ConsentInformation.instance.canRequestAds()) return false;
      if (_ios) await _requestTracking();
      await MobileAds.instance.initialize();
      return true;
    } on Object catch (e, st) {
      AppLogger.w('Ads unavailable', e, st);
      return false;
    }
  }

  /// Actualiza el consentimiento y muestra el formulario si hace falta.
  Future<void> _requestConsent() async {
    final updated = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      updated.complete,
      (error) => updated.completeError(error.message),
    );
    await updated.future;
    final dismissed = Completer<void>();
    await ConsentForm.loadAndShowConsentFormIfRequired((error) {
      if (error != null) AppLogger.w('Consent form: ${error.message}');
      dismissed.complete();
    });
    await dismissed.future;
  }

  /// En iOS pregunta una vez si se permite el rastreo; la respuesta no
  /// cambia si hay anuncios, solo si son personalizados.
  Future<void> _requestTracking() async {
    final status = await AppTrackingTransparency.trackingAuthorizationStatus;
    if (status == TrackingStatus.notDetermined) {
      await AppTrackingTransparency.requestTrackingAuthorization();
    }
  }

  @override
  Future<void> preloadInterstitial() async {
    if (_config.interstitial.isEmpty) return;
    if (_interstitial != null || _loading != null) return;
    if (!await prepare()) return;
    final loading = _loading = Completer<InterstitialAd?>();
    try {
      await InterstitialAd.load(
        adUnitId: _config.interstitial,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) {
            _interstitial = ad;
            _interstitialLoadedAt = _clock();
            _loading = null;
            loading.complete(ad);
          },
          onAdFailedToLoad: (error) {
            AppLogger.w('Interstitial failed to load: ${error.message}');
            _loading = null;
            loading.complete(null);
          },
        ),
      );
    } on Object catch (e, st) {
      AppLogger.w('Interstitial failed to load', e, st);
      _loading = null;
      if (!loading.isCompleted) loading.complete(null);
    }
  }

  @override
  Future<bool> showInterstitial({required Duration timeout}) async {
    _dropStaleInterstitial();
    var ad = _interstitial;
    if (ad == null) {
      unawaited(preloadInterstitial());
      final loading = _loading;
      if (loading == null) return false;
      ad = await loading.future.timeout(timeout, onTimeout: () => null);
      if (ad == null) return false;
    }
    _interstitial = null;
    final closed = Completer<bool>();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        unawaited(ad.dispose());
        if (!closed.isCompleted) closed.complete(true);
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        AppLogger.w('Interstitial failed to show: ${error.message}');
        unawaited(ad.dispose());
        if (!closed.isCompleted) closed.complete(false);
      },
    );
    try {
      await ad.show();
    } on Object catch (e, st) {
      AppLogger.w('Interstitial failed to show', e, st);
      return false;
    }
    final shown = await closed.future.timeout(
      interstitialShowLimit,
      onTimeout: () {
        AppLogger.w('Interstitial never reported closing');
        return false;
      },
    );
    if (shown) await _remember(_clock());
    return shown;
  }

  /// Descarta el video precargado si ya venció.
  void _dropStaleInterstitial() {
    final loadedAt = _interstitialLoadedAt;
    final ad = _interstitial;
    if (ad == null || loadedAt == null) return;
    if (_clock().difference(loadedAt) < interstitialMaxAge) return;
    _interstitial = null;
    _interstitialLoadedAt = null;
    unawaited(ad.dispose());
  }

  @override
  Future<bool> privacyOptionsRequired() async {
    final prepared = _prepared;
    if (!_config.isEnabled || prepared == null) return false;
    try {
      if (!await prepared) return false;
      return await ConsentInformation.instance
              .getPrivacyOptionsRequirementStatus() ==
          PrivacyOptionsRequirementStatus.required;
    } on Object catch (e, st) {
      AppLogger.w('Could not read the ad privacy options', e, st);
      return false;
    }
  }

  @override
  Future<void> showPrivacyOptions() async {
    final dismissed = Completer<void>();
    try {
      await ConsentForm.showPrivacyOptionsForm((error) {
        if (error != null) AppLogger.w('Privacy options: ${error.message}');
        if (!dismissed.isCompleted) dismissed.complete();
      });
      await dismissed.future;
    } on Object catch (e, st) {
      AppLogger.w('Could not show the ad privacy options', e, st);
    }
  }

  Future<void> _remember(DateTime at) async {
    try {
      await _preferences.setInt(_lastShownKey, at.millisecondsSinceEpoch);
    } on Object catch (e, st) {
      AppLogger.w('Could not save the last interstitial', e, st);
    }
  }

  @override
  Future<DateTime?> lastInterstitialAt() async {
    try {
      final millis = await _preferences.getInt(_lastShownKey);
      return millis == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(millis);
    } on Object {
      return null;
    }
  }
}

/// Sin anuncios (pruebas, escritorio o release sin ids).
class NoAdsRepository implements AdsRepository {
  /// Crea el repositorio vacío.
  const NoAdsRepository();

  @override
  Future<bool> prepare() async => false;

  @override
  String? get bannerUnitId => null;

  @override
  bool get hasInterstitial => false;

  @override
  Future<void> preloadInterstitial() async {}

  @override
  Future<bool> showInterstitial({required Duration timeout}) async => false;

  @override
  Future<DateTime?> lastInterstitialAt() async => null;

  @override
  Future<bool> privacyOptionsRequired() async => false;

  @override
  Future<void> showPrivacyOptions() async {}
}
