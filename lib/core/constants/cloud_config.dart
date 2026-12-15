import 'dart:math';

/// Configuración del modo internet (punto de encuentro en Cloudflare).
///
/// La URL del Worker entra al compilar con
/// `--dart-define=FRECU_CLOUD_URL=https://…`. Sin ella, el modo internet no
/// está disponible y la app funciona solo en la red local.
class CloudConfig {
  /// Crea la configuración con la URL base del Worker (`https://…`).
  const CloudConfig(this.baseUrl);

  /// La configuración que trae la compilación.
  static const CloudConfig fromEnvironment = CloudConfig(
    String.fromEnvironment('FRECU_CLOUD_URL'),
  );

  /// Sin punto de encuentro: solo red local.
  static const CloudConfig disabled = CloudConfig('');

  /// URL base del Worker, sin barra final; vacía si no hay modo internet.
  final String baseUrl;

  /// Si hay punto de encuentro configurado.
  bool get isEnabled => baseUrl.isNotEmpty;

  Uri get _base {
    final trimmed = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    return Uri.parse(trimmed);
  }

  Uri _socket(String path, [Map<String, String>? query]) {
    final base = _base;
    return base.replace(
      scheme: base.scheme == 'http' ? 'ws' : 'wss',
      path: '${base.path}$path',
      queryParameters: query,
    );
  }

  /// Cabecera HTTP con la versión instalada de la app.
  static const String appVersionHeader = 'X-Frecu-App-Version';

  /// Versión de respaldo cuando no se inyecta una explícita.
  static const String fallbackAppVersion = '1.0.0';

  /// WebSocket del anfitrión de la frecu [roomId] (el secreto viaja en la
  /// cabecera `Authorization: Bearer`, nunca en la query string).
  Uri hostSocket(String roomId) => _socket('/rooms/$roomId/host');

  /// Cabeceras de autenticación y versión para abrir `/rooms/<id>/host`.
  static Map<String, String> hostAuthHeaders(
    String secret, {
    String appVersion = fallbackAppVersion,
  }) => {'Authorization': 'Bearer $secret', appVersionHeader: appVersion};

  /// WebSocket de un invitado a la frecu [roomId].
  Uri guestSocket(String roomId) => _socket('/rooms/$roomId/guest');

  /// Endpoint que emite credenciales TURN para la frecu [roomId].
  Uri turnCredentials(String roomId) =>
      _base.replace(path: '${_base.path}/rooms/$roomId/turn');

  /// Enlace https para invitar a la frecu [roomId] (el código va en el
  /// fragmento, que no llega al Worker).
  Uri inviteLink(String roomId, Map<String, String> fragment) => _base.replace(
    path: '${_base.path}/j/$roomId',
    fragment: Uri(queryParameters: fragment).query,
  );

  /// Enlace corto para invitar a la frecu del [alias] que dio el Worker
  /// (`https://join.frecu.app/7KQ2X9#4827`): el [code] va en el fragmento,
  /// que no llega al Worker.
  Uri shortInviteLink(String alias, String code) =>
      _base.replace(path: '${_base.path}/$alias', fragment: code);

  /// Datos públicos de la frecu que tiene el [alias] (`GET /a/<alias>`):
  /// su id, su nombre y su nota, nunca el código.
  Uri aliasInfo(String alias) => _base.replace(path: '${_base.path}/a/$alias');

  /// Endpoint de la cuenta de Frecu en [path] (`/auth/google`, `/account`,
  /// `/pro/link`…). Ver `docs/cuentas.md`.
  Uri accountApi(String path) => _base.replace(path: '${_base.path}$path');

  /// Configuración remota de la app (`GET /config`).
  Uri get appConfig => _base.replace(path: '${_base.path}/config');

  /// Dónde vuelve el flujo web de «Iniciar sesión con Apple» en Android.
  Uri get appleCallback => accountApi('/auth/apple/callback');

  /// Cabecera con la sesión de la cuenta (la de `Authorization` es del
  /// secreto de la sala).
  static const String sessionHeader = 'X-Frecu-Session';

  /// Si [link] es un enlace `http(s)` del punto de encuentro: mismo host,
  /// sin importar mayúsculas. Sin punto de encuentro, nunca.
  bool isOwnLink(Uri link) {
    if (!isEnabled) return false;
    final scheme = link.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') return false;
    final host = link.host.toLowerCase();
    return host.isNotEmpty && host == _base.host.toLowerCase();
  }

  /// [link] como se lee en un mensaje: sin `https://`
  /// (`join.frecu.app/7KQ2X9#4827`).
  static String visibleLink(Uri link) =>
      link.toString().replaceFirst(RegExp('^https?://'), '');

  /// Si [value] tiene la forma de un alias: 6 caracteres de
  /// `23456789ABCDEFGHJKMNPQRSTUVWXYZ` (sin 0, O, 1, I ni L).
  static bool isAlias(String value) =>
      RegExp(r'^[2-9A-HJKMNP-Z]{6}$').hasMatch(value);

  /// Id nuevo de frecu por internet: 128 bits en hexadecimal.
  static String newRoomId([Random? random]) => _hex(16, random);

  /// Secreto nuevo del anfitrión: 128 bits en hexadecimal.
  static String newHostSecret([Random? random]) => _hex(16, random);

  /// Si [value] tiene la forma de un id de frecu por internet.
  static bool isRoomId(String value) =>
      RegExp(r'^[0-9a-f]{32}$').hasMatch(value);

  static String _hex(int bytes, Random? random) {
    final source = random ?? Random.secure();
    final buffer = StringBuffer();
    for (var i = 0; i < bytes; i++) {
      buffer.write(source.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }
}
