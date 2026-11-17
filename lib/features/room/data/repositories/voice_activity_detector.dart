import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;

/// Umbral fijo de voz en micrófono abierto, en dBFS sobre el `audioLevel` de
/// WebRTC (amplitud lineal de 0 a 1, ya con supresión de ruido y eco). Con
/// ruido de fondo el umbral sube con el piso de ruido
/// ([openMicNoiseMarginDb]); nunca baja de este.
///
/// −36 dBFS (≈ 0,016) es un cuarto del VU (`voiceMeterLevel`): la voz a
/// distancia normal pica entre −25 y −10 dBFS y el ruido de fondo, tras la
/// supresión, suele quedar por debajo de −45. **Falta ajustarlo en teléfonos
/// reales**: súbelo (p. ej. −30) si el ruido enciende el indicador y bájalo
/// (p. ej. −42) si una voz baja no lo enciende.
const double openMicVoiceThresholdDb = -36;

/// Cuánto sigue «hablando» alguien después de su último nivel sobre el
/// umbral: cubre las pausas entre sílabas y palabras para que el indicador
/// no parpadee.
const Duration openMicVoiceHold = Duration(milliseconds: 400);

/// Retención con la app en segundo plano, donde el nivel se lee cada
/// `backgroundVoiceLevelInterval` (500 ms): dos lecturas y un margen, para
/// que la voz no se apague entre una y otra.
const Duration backgroundVoiceHold = Duration(milliseconds: 1100);

/// Cuánto debe superar la voz al piso de ruido, en dB: el ruido constante
/// (motor, viento) fluctúa unos pocos dB alrededor de su piso y la voz cerca
/// del micrófono lo supera con holgura.
const double openMicNoiseMarginDb = 10;

/// Lecturas de nivel (distintas de 0) de las que sale el piso de ruido: el
/// mínimo de las últimas 30, unos 3 s con `voiceLevelInterval`. Entre
/// palabras siempre hay una lectura baja, así que hablar seguido no lo sube.
const int openMicNoiseWindow = 30;

/// Decide si hay voz a partir del nivel: se enciende en cuanto un nivel
/// supera el umbral y se apaga cuando pasa [hold] sin ninguno que lo supere.
///
/// El umbral ([currentThreshold]) es el fijo ([threshold]) mientras no haya
/// [noiseWindow] lecturas; después, el mayor entre el fijo y el piso de ruido
/// ([noiseFloor], el mínimo de las últimas [noiseWindow] lecturas distintas
/// de 0) por el margen ([noiseMargin]). Así el ruido constante deja de ser voz
/// al llenarse la ventana, y una pausa más baja baja el piso al instante.
///
/// [onChanged] se llama solo cuando cambia, nunca al [reset].
class VoiceActivityDetector {
  /// Crea el detector con el umbral en dBFS, la retención, el margen sobre el
  /// piso de ruido en dB y las lecturas de las que sale el piso.
  VoiceActivityDetector({
    required this.onChanged,
    double thresholdDb = openMicVoiceThresholdDb,
    this.hold = openMicVoiceHold,
    double noiseMarginDb = openMicNoiseMarginDb,
    this.noiseWindow = openMicNoiseWindow,
  }) : threshold = math.pow(10, thresholdDb / 20).toDouble(),
       noiseMargin = math.pow(10, noiseMarginDb / 20).toDouble();

  /// Recibe cada cambio de [isActive].
  final void Function(bool active) onChanged;

  /// Umbral fijo en amplitud lineal, de 0 a 1: el mínimo del umbral.
  final double threshold;

  /// Retención tras el último nivel sobre el umbral. Puede cambiarse (p. ej.
  /// a [backgroundVoiceHold] en segundo plano); cuenta desde el siguiente
  /// nivel sobre el umbral.
  Duration hold;

  /// Cuántas veces la voz debe superar el piso de ruido, en amplitud lineal.
  final double noiseMargin;

  /// Lecturas distintas de 0 de las que sale el piso de ruido.
  final int noiseWindow;

  final Queue<double> _window = Queue<double>();
  Timer? _holdTimer;
  double _level = 0;
  bool _active = false;

  /// Hay voz.
  bool get isActive => _active;

  /// Piso de ruido en amplitud lineal: el mínimo de las últimas
  /// [noiseWindow] lecturas distintas de 0, o nulo hasta tenerlas.
  double? get noiseFloor =>
      _window.length < noiseWindow ? null : _window.reduce(math.min);

  /// Umbral actual en amplitud lineal: el fijo o, si es mayor, el piso de
  /// ruido por el margen.
  double get currentThreshold {
    final floor = noiseFloor;
    return floor == null ? threshold : math.max(threshold, floor * noiseMargin);
  }

  /// Recibe un nivel nuevo, de 0 a 1. Un 0 (sin medida) no cuenta para el
  /// piso de ruido.
  void add(double level) {
    _level = level;
    if (level > 0) {
      _window.addLast(level);
      if (_window.length > noiseWindow) _window.removeFirst();
    }
    if (level < currentThreshold) return;
    _holdTimer?.cancel();
    _holdTimer = Timer(hold, _release);
    if (_active) return;
    _active = true;
    onChanged(true);
  }

  /// Fin de la retención. Los niveles llegan solo cuando cambian: si el
  /// último sigue sobre el umbral (p. ej. una voz saturada en 1), la voz
  /// sigue.
  void _release() {
    if (_level >= currentThreshold) {
      _holdTimer = Timer(hold, _release);
      return;
    }
    _holdTimer = null;
    _active = false;
    onChanged(false);
  }

  /// Vuelve al silencio sin avisar, p. ej. al cerrar el micrófono. Conserva
  /// el piso de ruido: al reabrir con el mismo ruido no vuelve a ser voz.
  void reset() {
    _holdTimer?.cancel();
    _holdTimer = null;
    _level = 0;
    _active = false;
  }
}
