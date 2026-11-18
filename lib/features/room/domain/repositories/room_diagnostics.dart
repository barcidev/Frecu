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

/// Fuente opcional del micrófono y la salida que usa de verdad la voz.
abstract interface class AudioDeviceDiagnostics {
  /// `micDev` y `outDev` (`tipo` o `tipo:nombre`, sin nombres de Bluetooth);
  /// sin los que no se saben.
  Future<Map<String, Object?>> get audioDeviceFields;
}

/// Fuente opcional del diagnóstico de la sala: relé, señalización y latido.
abstract interface class RoomDiagnostics {
  /// Campos clave=valor de la sala (sin datos personales).
  Map<String, Object?> get diagnosticFields;
}
