// Réplica en Dart de la medida por tramo de `WindFeatures`
// (android/app/src/main/kotlin/com/frecu/frecu/WindFeatures.kt): parte de
// la energía sobre [highHz] y cruces por cero, con las mismas constantes.
// `wind_features_test.dart` comprueba que coinciden.
import 'wind_suppressor_model.dart';

/// Constantes de `WindFeatures`, por su nombre en Dart (`highHz` → `HIGH_HZ`).
const Map<String, double> windFeaturesConstants = {
  'highHz': highHz,
  'levelMinDb': levelMinDb,
};

const double highHz = 2000;
const double levelMinDb = -120;

/// Mide tramos sin cambiarlos, como `WindFeatures.measure`.
class WindFeaturesModel {
  WindFeaturesModel(double rate)
    : _high1 = ModelBiquad.highPass(highHz, rate, 0.5411961),
      _high2 = ModelBiquad.highPass(highHz, rate, 1.3065630);

  final ModelBiquad _high1;
  final ModelBiquad _high2;
  double _previous = 0;

  /// Parte de la energía del último tramo sobre [highHz], de 0 a 1.
  double highRatio = 0;

  /// Cruces por cero del último tramo, de 0 a 1.
  double zeroCrossings = 0;

  void measure(List<double> x) {
    var total = 0.0;
    var high = 0.0;
    var crossings = 0;
    var prev = _previous;
    for (final s in x) {
      total += s * s;
      final y = _high2.next(_high1.next(s));
      high += y * y;
      if ((s >= 0) != (prev >= 0)) crossings++;
      prev = s;
    }
    _previous = prev;
    highRatio = total > 0 ? high / total : 0;
    zeroCrossings = x.isEmpty ? 0 : crossings / x.length;
  }
}
