import Foundation

/// Limitador suave: envolvente de pico (ataque 1 ms, liberación 80 ms) que baja
/// la ganancia por encima del umbral; lo que aún lo pase antes de que la
/// ganancia baje se dobla con `tanh` hacia el techo, sin recorte duro. Para
/// enlazar canales, `gain` recibe el pico de todos y la ganancia se aplica a
/// cada uno antes de `fold`.
struct SoftLimiter {
  private let threshold: Double
  private let ceiling: Double
  private let attack: Double
  private let release: Double
  private var envelope = 0.0

  init(sampleRate: Double, fullScale: Double, thresholdDb: Double, ceilingDb: Double) {
    threshold = fullScale * pow(10, thresholdDb / 20)
    ceiling = fullScale * pow(10, ceilingDb / 20)
    attack = exp(-1 / (0.001 * sampleRate))
    release = exp(-1 / (0.080 * sampleRate))
  }

  /// Ganancia para una muestra de pico `level` (≥ 0).
  mutating func gain(_ level: Double) -> Double {
    let coef = level > envelope ? attack : release
    envelope = coef * envelope + (1 - coef) * level
    return envelope > threshold ? threshold / envelope : 1
  }

  /// Dobla con `tanh` hacia el techo lo que pase el umbral.
  func fold(_ y: Double) -> Double {
    let magnitude = abs(y)
    guard magnitude > threshold else { return y }
    let room = ceiling - threshold
    let folded = threshold + room * tanh((magnitude - threshold) / room)
    return y < 0 ? -folded : folded
  }
}

/// Tipo de filtro de un `Biquad`.
enum BiquadKind {
  case highPass, lowShelf, peaking, highShelf
}

/// Sección de segundo orden (forma directa I) del recetario de RBJ.
struct Biquad {
  private(set) var b0, b1, b2, a1, a2: Double
  private var x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0

  init(b0: Double, b1: Double, b2: Double, a1: Double, a2: Double) {
    self.b0 = b0
    self.b1 = b1
    self.b2 = b2
    self.a1 = a1
    self.a2 = a2
  }

  mutating func next(_ x: Double) -> Double {
    let y = b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
    x2 = x1
    x1 = x
    y2 = y1
    y1 = y
    return y
  }

  /// Toma los coeficientes de `other` y conserva su propio estado.
  mutating func retune(to other: Biquad) {
    b0 = other.b0
    b1 = other.b1
    b2 = other.b2
    a1 = other.a1
    a2 = other.a2
  }

  /// Fábrica por tipo; la frecuencia se acota por debajo de Nyquist y Q a un
  /// mínimo positivo. `gainDb` no cuenta en el paso alto.
  static func make(
    _ kind: BiquadKind, hz: Double, sampleRate: Double, q: Double, gainDb: Double
  ) -> Biquad {
    let f = min(max(hz, 1), 0.49 * sampleRate)
    let qq = max(q, 0.01)
    switch kind {
    case .highPass: return highPass(cutoff: f, sampleRate: sampleRate, q: qq)
    case .lowShelf: return lowShelf(cutoff: f, sampleRate: sampleRate, q: qq, gainDb: gainDb)
    case .peaking: return peaking(center: f, sampleRate: sampleRate, q: qq, gainDb: gainDb)
    case .highShelf: return highShelf(cutoff: f, sampleRate: sampleRate, q: qq, gainDb: gainDb)
    }
  }

  static func highPass(cutoff: Double, sampleRate: Double, q: Double) -> Biquad {
    let w0 = 2 * Double.pi * cutoff / sampleRate
    let alpha = sin(w0) / (2 * q)
    let c = cos(w0)
    let a0 = 1 + alpha
    return Biquad(
      b0: (1 + c) / 2 / a0, b1: -(1 + c) / a0, b2: (1 + c) / 2 / a0,
      a1: -2 * c / a0, a2: (1 - alpha) / a0)
  }

  static func lowPass(cutoff: Double, sampleRate: Double, q: Double) -> Biquad {
    let w0 = 2 * Double.pi * cutoff / sampleRate
    let alpha = sin(w0) / (2 * q)
    let c = cos(w0)
    let a0 = 1 + alpha
    return Biquad(
      b0: (1 - c) / 2 / a0, b1: (1 - c) / a0, b2: (1 - c) / 2 / a0,
      a1: -2 * c / a0, a2: (1 - alpha) / a0)
  }

  /// Campana: realza o corta `gainDb` alrededor de `center`.
  static func peaking(center: Double, sampleRate: Double, q: Double, gainDb: Double) -> Biquad {
    let a = pow(10, gainDb / 40)
    let w0 = 2 * Double.pi * center / sampleRate
    let alpha = sin(w0) / (2 * q)
    let c = cos(w0)
    let a0 = 1 + alpha / a
    return Biquad(
      b0: (1 + alpha * a) / a0, b1: -2 * c / a0, b2: (1 - alpha * a) / a0,
      a1: -2 * c / a0, a2: (1 - alpha / a) / a0)
  }

  /// Estante bajo: realza o corta `gainDb` por debajo de `cutoff`.
  static func lowShelf(cutoff: Double, sampleRate: Double, q: Double, gainDb: Double) -> Biquad {
    let a = pow(10, gainDb / 40)
    let w0 = 2 * Double.pi * cutoff / sampleRate
    let alpha = sin(w0) / (2 * q)
    let c = cos(w0)
    let k = 2 * a.squareRoot() * alpha
    let a0 = (a + 1) + (a - 1) * c + k
    return Biquad(
      b0: a * ((a + 1) - (a - 1) * c + k) / a0,
      b1: 2 * a * ((a - 1) - (a + 1) * c) / a0,
      b2: a * ((a + 1) - (a - 1) * c - k) / a0,
      a1: -2 * ((a - 1) + (a + 1) * c) / a0,
      a2: ((a + 1) + (a - 1) * c - k) / a0)
  }

  /// Estante alto: realza o corta `gainDb` por encima de `cutoff`.
  static func highShelf(cutoff: Double, sampleRate: Double, q: Double, gainDb: Double) -> Biquad {
    let a = pow(10, gainDb / 40)
    let w0 = 2 * Double.pi * cutoff / sampleRate
    let alpha = sin(w0) / (2 * q)
    let c = cos(w0)
    let k = 2 * a.squareRoot() * alpha
    let a0 = (a + 1) - (a - 1) * c + k
    return Biquad(
      b0: a * ((a + 1) + (a - 1) * c + k) / a0,
      b1: -2 * a * ((a - 1) + (a + 1) * c) / a0,
      b2: a * ((a + 1) + (a - 1) * c - k) / a0,
      a1: 2 * ((a - 1) - (a + 1) * c) / a0,
      a2: ((a + 1) - (a - 1) * c - k) / a0)
  }
}
