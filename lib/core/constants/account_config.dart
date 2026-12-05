/// Ids de cliente para entrar con Google y Apple. Entran al compilar con
/// `--dart-define` (ver `docs/cuentas.md`); sin ellos, ese botón no aparece.
class AccountConfig {
  /// Crea la configuración con los ids dados (vacío = sin ese proveedor).
  const AccountConfig({
    this.googleServerClientId = '',
    this.googleIosClientId = '',
    this.appleServiceId = '',
  });

  /// La configuración que trae la compilación.
  static const AccountConfig fromEnvironment = AccountConfig(
    // ignore: avoid_redundant_argument_values, sin define es vacío.
    googleServerClientId: String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID'),
    // ignore: avoid_redundant_argument_values, sin define es vacío.
    googleIosClientId: String.fromEnvironment('GOOGLE_IOS_CLIENT_ID'),
    // ignore: avoid_redundant_argument_values, sin define es vacío.
    appleServiceId: String.fromEnvironment('APPLE_SERVICE_ID'),
  );

  /// Cliente OAuth «Web» de Google: el `aud` de los tokens que valida el
  /// servidor. Android lo exige.
  final String googleServerClientId;

  /// Cliente OAuth «iOS» de Google.
  final String googleIosClientId;

  /// Services ID de Apple para entrar con Apple en Android (flujo web).
  final String appleServiceId;
}
