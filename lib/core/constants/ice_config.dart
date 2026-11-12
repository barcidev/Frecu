/// Opciones de ICE que entran al compilar.
///
/// `--dart-define=FRECU_FORCE_RELAY=true` fuerza que la voz use solo
/// candidatos de relevo (TURN): sirve para medir el consumo de datos del
/// relé. Solo para pruebas de consumo; sin TURN la voz no conecta.
abstract final class IceConfig {
  /// Si la compilación fuerza el relevo por TURN.
  static const bool forceRelay = bool.fromEnvironment('FRECU_FORCE_RELAY');
}
