// Réplica en Dart de `WindSuppressor` (android/app/src/main/kotlin/com/frecu/
// frecu/WindSuppressor.kt) para probar el algoritmo con señales sintéticas
// en `flutter test`: mismas constantes y mismo orden de operaciones.
// `wind_suppressor_test.dart` comprueba que las constantes coinciden.
import 'dart:math' as math;
import 'dart:typed_data';

/// Constantes del supresor, por su nombre en Dart; en Kotlin van en
/// mayúsculas con guiones bajos (`windMaxHz` → `WIND_MAX_HZ`).
const Map<String, double> windSuppressorConstants = {
  'baseHz': baseHz,
  'windMinHz': windMinHz,
  'windMaxHz': windMaxHz,
  'lowRatioStart': lowRatioStart,
  'lowRatioFull': lowRatioFull,
  'voiceLowStart': voiceLowStart,
  'voiceLowFull': voiceLowFull,
  'minLevelDb': minLevelDb,
  'pitchLowHz': pitchLowHz,
  'pitchHighHz': pitchHighHz,
  'pitchRateHz': pitchRateHz,
  'pitchMinHz': pitchMinHz,
  'pitchMaxHz': pitchMaxHz,
  'pitchWindowS': pitchWindowS,
  'pitchMinDb': pitchMinDb,
  'voicedCorr': voicedCorr,
  'voiceWindowFrames': voiceWindowFrames,
  'voiceMinFrames': voiceMinFrames,
  'voiceHoldS': voiceHoldS,
  'gateLevelDb': gateLevelDb,
  'maxAttDb': maxAttDb,
  'windAttackS': windAttackS,
  'windReleaseS': windReleaseS,
  'gainDownS': gainDownS,
  'gainUpVoiceS': gainUpVoiceS,
  'gainUpS': gainUpS,
  'windOnAmount': windOnAmount,
  'frameS': frameS,
};

const double baseHz = 250;
const double windMinHz = 30;
const double windMaxHz = 500;
const double lowRatioStart = 0.45;
const double lowRatioFull = 0.65;
const double voiceLowStart = 0.75;
const double voiceLowFull = 0.90;
const double minLevelDb = -60;
const double pitchLowHz = 500;
const double pitchHighHz = 1500;
const double pitchRateHz = 4000;
const double pitchMinHz = 80;
const double pitchMaxHz = 400;
const double pitchWindowS = 0.040;
const double pitchMinDb = -70;
const double voicedCorr = 0.55;
const double voiceWindowFrames = 5;
const double voiceMinFrames = 3;
const double voiceHoldS = 0.250;
const double gateLevelDb = -45;
const double maxAttDb = 20;
const double windAttackS = 0.020;
const double windReleaseS = 0.300;
const double gainDownS = 0.010;
const double gainUpVoiceS = 0.010;
const double gainUpS = 0.300;
const double windOnAmount = 0.5;
const double frameS = 0.010;

const double _fullScale = 32768;

/// Q de las dos secciones de un Butterworth de 4.º orden.
const List<double> _q4 = [0.5411961, 1.3065630];

/// Q de un Butterworth de 2.º orden.
const double _q2 = 0.70710678;

/// Biquad RBJ en forma directa I, como `Biquad` de Kotlin.
class ModelBiquad {
  ModelBiquad.highPass(double freq, double rate, double q) {
    tuneHighPass(freq, rate, q);
  }

  ModelBiquad.lowPass(double freq, double rate, double q) {
    final w0 = 2 * math.pi * freq / rate;
    final alpha = math.sin(w0) / (2 * q);
    final c = math.cos(w0);
    _set((1 - c) / 2, 1 - c, (1 - c) / 2, 1 + alpha, -2 * c, 1 - alpha);
  }

  double _b0 = 1;
  double _b1 = 0;
  double _b2 = 0;
  double _a1 = 0;
  double _a2 = 0;
  double _x1 = 0;
  double _x2 = 0;
  double _y1 = 0;
  double _y2 = 0;

  /// Recalcula el paso alto conservando el estado.
  void tuneHighPass(double freq, double rate, double q) {
    final w0 = 2 * math.pi * freq / rate;
    final alpha = math.sin(w0) / (2 * q);
    final c = math.cos(w0);
    _set((1 + c) / 2, -(1 + c), (1 + c) / 2, 1 + alpha, -2 * c, 1 - alpha);
  }

  void _set(double b0, double b1, double b2, double a0, double a1, double a2) {
    _b0 = b0 / a0;
    _b1 = b1 / a0;
    _b2 = b2 / a0;
    _a1 = a1 / a0;
    _a2 = a2 / a0;
  }

  double next(double x) {
    final y = _b0 * x + _b1 * _x1 + _b2 * _x2 - _a1 * _y1 - _a2 * _y2;
    _x2 = _x1;
    _x1 = x;
    _y2 = _y1;
    _y1 = y;
    return y;
  }
}

/// Réplica del supresor: procesa en el sitio tramos de 10 ms a escala de
/// 16 bits, con el paso alto base a [baseHz] incluido.
class WindSuppressorModel {
  WindSuppressorModel(this.rate)
    : _decimation = math.max(1, (rate / pitchRateHz).round()) {
    final decRate = rate / _decimation;
    _minLag = (decRate / pitchMaxHz).floor();
    _maxLag = (decRate / pitchMinHz).ceil();
    _window = (pitchWindowS * decRate).round();
    _history = Float64List(_window + _maxLag + 1);
    _pending = Float64List((rate * frameS / _decimation).ceil() + 1);
    _base1 = ModelBiquad.highPass(baseHz, rate, _q4[0]);
    _base2 = ModelBiquad.highPass(baseHz, rate, _q4[1]);
    _moving = ModelBiquad.highPass(windMinHz, rate, _q2);
    _bandHigh1 = ModelBiquad.highPass(pitchLowHz, rate, _q4[0]);
    _bandHigh2 = ModelBiquad.highPass(pitchLowHz, rate, _q4[1]);
    _bandLow1 = ModelBiquad.lowPass(pitchHighHz, rate, _q4[0]);
    _bandLow2 = ModelBiquad.lowPass(pitchHighHz, rate, _q4[1]);
    _windAttack = math.exp(-frameS / windAttackS);
    _windRelease = math.exp(-frameS / windReleaseS);
    _gainDown = math.exp(-1 / (gainDownS * rate));
    _gainUpVoice = math.exp(-1 / (gainUpVoiceS * rate));
    _gainUp = math.exp(-1 / (gainUpS * rate));
    _holdFrames = (voiceHoldS / frameS).round();
  }

  final double rate;
  final int _decimation;
  late final int _minLag;
  late final int _maxLag;
  late final int _window;
  late final Float64List _history;
  late Float64List _pending;
  late final ModelBiquad _base1;
  late final ModelBiquad _base2;
  late final ModelBiquad _moving;
  late final ModelBiquad _bandHigh1;
  late final ModelBiquad _bandHigh2;
  late final ModelBiquad _bandLow1;
  late final ModelBiquad _bandLow2;
  late final double _windAttack;
  late final double _windRelease;
  late final double _gainDown;
  late final double _gainUpVoice;
  late final double _gainUp;
  late final int _holdFrames;

  int _phase = 0;
  int _hold = 0;

  /// Últimos [voiceWindowFrames] tramos con tono (bits, el más nuevo abajo).
  int _voicedBits = 0;

  /// Cantidad de grave (por `lowRatio`) suavizada, de 0 a 1: mueve el paso
  /// alto móvil.
  double wind = 0;

  /// Cantidad de compuerta suavizada, de 0 a 1: sonido fuerte sin voz.
  double gate = 0;

  /// Ganancia general actual (lineal).
  double gain = 1;

  /// Fuerza del tono del último tramo.
  double pitch = 0;

  /// Corte actual del paso alto móvil, en Hz.
  double cutoff = windMinHz;

  /// Si el último tramo cuenta como voz.
  bool voice = false;

  int frames = 0;
  int windFrames = 0;
  double inEnergy = 0;
  double outEnergy = 0;

  void process(List<double> x) {
    final n = x.length;
    if (_pending.length < n ~/ _decimation + 1) {
      _pending = Float64List(n ~/ _decimation + 1);
    }
    var total = 0.0;
    var high = 0.0;
    var fresh = 0;
    for (var i = 0; i < n; i++) {
      final s = x[i];
      total += s * s;
      if (++_phase >= _decimation) {
        _phase = 0;
        _pending[fresh++] = _bandLow2.next(
          _bandLow1.next(_bandHigh2.next(_bandHigh1.next(s))),
        );
      } else {
        _bandLow2.next(_bandLow1.next(_bandHigh2.next(_bandHigh1.next(s))));
      }
      final y = _base2.next(_base1.next(s));
      high += y * y;
      x[i] = y;
    }
    if (fresh > 0) {
      final h = _history;
      final keep = h.length - fresh;
      h.setRange(0, keep, h, fresh);
      h.setRange(keep, h.length, _pending);
      pitch = _pitchStrength();
    }
    voice = updateVoice(pitch);
    final level = n > 0 ? _db(total / n) : -200.0;
    final lowRatio = total > 0 ? 1 - high / total : 0.0;
    final start = voice ? voiceLowStart : lowRatioStart;
    final full = voice ? voiceLowFull : lowRatioFull;
    final target = level >= minLevelDb
        ? ((lowRatio - start) / (full - start)).clamp(0.0, 1.0)
        : 0.0;
    final coef = target > wind ? _windAttack : _windRelease;
    wind = coef * wind + (1 - coef) * target;
    cutoff = windMinHz * math.pow(windMaxHz / windMinHz, wind);
    _moving.tuneHighPass(cutoff, rate, _q2);
    // La compuerta solo se cierra sin voz, en un tramo sin tono y sobre
    // [gateLevelDb]; con voz se abre de golpe.
    final gateTarget = !voice && pitch < voicedCorr && level >= gateLevelDb
        ? 1.0
        : 0.0;
    final gateCoef = gateTarget > gate ? _windAttack : _windRelease;
    gate = voice ? 0 : gateCoef * gate + (1 - gateCoef) * gateTarget;
    final goal = voice ? 1.0 : math.pow(10, -maxAttDb * gate / 20).toDouble();
    final up = voice ? _gainUpVoice : _gainUp;
    var out = 0.0;
    for (var i = 0; i < n; i++) {
      final c = goal < gain ? _gainDown : up;
      gain = c * gain + (1 - c) * goal;
      final y = _moving.next(x[i]) * gain;
      out += y * y;
      x[i] = y;
    }
    frames++;
    if (gate >= windOnAmount) {
      windFrames++;
      inEnergy += total;
      outEnergy += out;
    }
  }

  /// Hay voz si al menos [voiceMinFrames] de los últimos [voiceWindowFrames]
  /// tramos tuvieron tono ≥ [voicedCorr], o si eso pasó en los últimos
  /// [voiceHoldS]. Las ventanas con tono sueltas (el soplido las tiene) no
  /// cuentan.
  bool updateVoice(double pitch) {
    final mask = (1 << voiceWindowFrames.toInt()) - 1;
    _voicedBits = ((_voicedBits << 1) | (pitch >= voicedCorr ? 1 : 0)) & mask;
    var voiced = 0;
    for (var b = _voicedBits; b != 0; b >>= 1) {
      voiced += b & 1;
    }
    if (voiced >= voiceMinFrames) {
      _hold = _holdFrames;
    } else if (_hold > 0) {
      _hold--;
    }
    return _hold > 0;
  }

  /// Mayor máximo local de la autocorrelación normalizada entre los retardos
  /// de [pitchMaxHz] y [pitchMinHz]; 0 sin picos o con poca energía.
  double _pitchStrength() {
    final h = _history;
    final end = h.length;
    final start = end - _window;
    var energy = 0.0;
    for (var i = start; i < end; i++) {
      energy += h[i] * h[i];
    }
    if (_db(energy / _window) < pitchMinDb) return 0;
    var best = 0.0;
    var before = 0.0;
    var previous = 0.0;
    for (var lag = _minLag - 1; lag <= _maxLag; lag++) {
      var cross = 0.0;
      var lagged = 0.0;
      for (var i = start; i < end; i++) {
        final b = h[i - lag];
        cross += h[i] * b;
        lagged += b * b;
      }
      final r = lagged > 0 ? cross / math.sqrt(energy * lagged) : 0.0;
      if (lag > _minLag &&
          previous >= before &&
          previous >= r &&
          previous > best) {
        best = previous;
      }
      before = previous;
      previous = r;
    }
    return best;
  }

  static double _db(double meanSquare) => meanSquare <= 0
      ? -200
      : 10 * math.log(meanSquare / (_fullScale * _fullScale)) / math.ln10;
}

/// El paso alto fijo de antes (Butterworth de 4.º orden a [baseHz]).
class BaseHighPassModel {
  BaseHighPassModel(double rate)
    : _a = ModelBiquad.highPass(baseHz, rate, _q4[0]),
      _b = ModelBiquad.highPass(baseHz, rate, _q4[1]);

  final ModelBiquad _a;
  final ModelBiquad _b;

  void process(List<double> x) {
    for (var i = 0; i < x.length; i++) {
      x[i] = _b.next(_a.next(x[i]));
    }
  }
}
