/// Lo que la voz sabe contar para el registro de diagnóstico, si el
/// repositorio lo admite (un doble de `VoiceRepository` no).
///
/// `micLevel` es el nivel propio de 0 a 1 (`audioLevel`), `micRmsDb` el RMS
/// del micrófono desde la lectura anterior en dBFS y `links`, por id del
/// par, los campos clave=valor de cada enlace.
typedef LinkDiagnosticsSnapshot = ({
  double? micLevel,
  double? micRmsDb,
  Map<String, Map<String, Object?>> links,
});

/// Fuente opcional del diagnóstico de los enlaces de voz.
abstract interface class LinkDiagnostics {
  /// Lee el estado de cada enlace (sin datos personales).
  Future<LinkDiagnosticsSnapshot> get linkDiagnostics;
}

/// Fuente opcional del diagnóstico de la sala: relé, señalización y latido.
abstract interface class RoomDiagnostics {
  /// Campos clave=valor de la sala (sin datos personales).
  Map<String, Object?> get diagnosticFields;
}
