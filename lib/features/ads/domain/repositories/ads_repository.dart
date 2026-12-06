/// Anuncios de la versión gratis (AdMob): un banner en el inicio y un video
/// antes de abrir una frecu. Nada de esto bloquea la app: sin internet, sin
/// consentimiento o si un anuncio no carga, simplemente no hay anuncio.
abstract interface class AdsRepository {
  /// Pide el consentimiento que exija la ley (Google UMP; en iOS, además, el
  /// permiso de rastreo) y prepara los anuncios. Devuelve si se pueden
  /// pedir anuncios; se puede llamar varias veces.
  Future<bool> prepare();

  /// Id del bloque de anuncios del banner, o nulo si no hay banner.
  String? get bannerUnitId;

  /// Si hay video antes de abrir una frecu.
  bool get hasInterstitial;

  /// Empieza a cargar el video para tenerlo listo al abrir una frecu.
  Future<void> preloadInterstitial();

  /// Muestra el video si carga antes de [timeout] y espera a que se cierre.
  /// Devuelve si salió.
  Future<bool> showInterstitial({required Duration timeout});

  /// Cuándo salió el último video, o nulo.
  Future<DateTime?> lastInterstitialAt();

  /// Si la ley exige ofrecer cambiar el consentimiento de anuncios (Europa y
  /// Reino Unido, con anuncios ya preparados en esta sesión).
  Future<bool> privacyOptionsRequired();

  /// Abre el formulario de Google para cambiar el consentimiento.
  Future<void> showPrivacyOptions();
}
