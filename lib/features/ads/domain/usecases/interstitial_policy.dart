/// Cuándo puede salir el video antes de abrir una frecu.
///
/// Solo en la versión gratis, solo a quien abre la frecu (no se llama al
/// unirse, en una reconexión ni en un traspaso) y como mucho uno cada
/// [minGap], para no castigar a quien cierra y vuelve a abrir.
class InterstitialPolicy {
  /// Crea la regla con la espera mínima [minGap] entre dos videos.
  const InterstitialPolicy({this.minGap = const Duration(minutes: 20)});

  /// Espera mínima entre dos videos.
  final Duration minGap;

  /// Si puede salir un video en [now]: no con Pro ni si el último
  /// ([lastShownAt]) salió hace menos de [minGap]. Un último en el futuro
  /// (reloj cambiado) no bloquea.
  bool allows({
    required bool pro,
    required DateTime now,
    DateTime? lastShownAt,
  }) {
    if (pro) return false;
    if (lastShownAt == null || lastShownAt.isAfter(now)) return true;
    return now.difference(lastShownAt) >= minGap;
  }
}
