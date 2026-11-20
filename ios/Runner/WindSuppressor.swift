import Foundation

/// Supresor de viento de un solo micrófono, como `WindSuppressor.kt` (mismas
/// constantes y mismo orden; réplica en Dart en
/// `test/features/room/data/wind_suppressor_model.dart`). Procesa en el sitio
/// tramos de 10 ms a escala de 16 bits e incluye el paso alto base a 250 Hz.
/// Hay voz si al menos 3 de los últimos 5 tramos tienen tono (autocorrelación
/// con pico ≥ 0,55 entre 80 y 400 Hz en la banda de 500–1500 Hz), y dura
/// 250 ms. Sin voz y sobre −45 dBFS la compuerta baja la ganancia hasta
/// 20 dB; la parte grave (`lowRatio`) solo sube un paso alto móvil hasta
/// 500 Hz. Clase y no estructura: sus arreglos se modifican en
/// el sitio, sin copias por tramo en el hilo de audio.
final class WindSuppressor {
  static let baseHz = 250.0
  static let windMinHz = 30.0
  static let windMaxHz = 500.0
  static let lowRatioStart = 0.45
  static let lowRatioFull = 0.65
  static let voiceLowStart = 0.75
  static let voiceLowFull = 0.90
  static let minLevelDb = -60.0
  static let pitchLowHz = 500.0
  static let pitchHighHz = 1500.0
  static let pitchRateHz = 4000.0
  static let pitchMinHz = 80.0
  static let pitchMaxHz = 400.0
  static let pitchWindowS = 0.040
  static let pitchMinDb = -70.0
  static let voicedCorr = 0.55
  static let voiceWindowFrames = 5
  static let voiceMinFrames = 3
  static let voiceHoldS = 0.250
  static let gateLevelDb = -45.0
  static let maxAttDb = 20.0
  static let windAttackS = 0.020
  static let windReleaseS = 0.300
  static let gainDownS = 0.010
  static let gainUpVoiceS = 0.010
  static let gainUpS = 0.300
  static let windOnAmount = 0.5
  static let frameS = 0.010
  private static let fullScale = 32768.0
  private static let q4a = 0.5411961
  private static let q4b = 1.3065630
  private static let q2 = 0.70710678

  private let sampleRate: Double
  private let decimation: Int
  private let minLag: Int
  private let maxLag: Int
  private let window: Int
  private var history: [Double]
  private var pending: [Double]

  private var base1: Biquad
  private var base2: Biquad
  private var moving: Biquad
  private var bandHigh1: Biquad
  private var bandHigh2: Biquad
  private var bandLow1: Biquad
  private var bandLow2: Biquad

  private let windAttack: Double
  private let windRelease: Double
  private let gainDown: Double
  private let gainUpVoice: Double
  private let gainUp: Double
  private let holdFrames: Int

  private var phase = 0
  private var hold = 0
  /// Últimos `voiceWindowFrames` tramos con tono (bits, el más nuevo abajo).
  private var voicedBits = 0
  /// Cantidad de grave por `lowRatio`, de 0 a 1: mueve el paso alto móvil.
  private(set) var wind = 0.0
  /// Cantidad de compuerta, de 0 a 1: sonido fuerte sin voz.
  private(set) var gate = 0.0
  private(set) var gain = 1.0
  private(set) var cutoff = WindSuppressor.windMinHz
  private(set) var voice = false
  private var pitch = 0.0
  private var frameTotal = 0.0
  private var frameHigh = 0.0

  /// Tramos procesados y con la compuerta cerrada, y energía de entrada y salida en estos.
  private(set) var frames = 0
  private(set) var windFrames = 0
  private(set) var inEnergy = 0.0
  private(set) var outEnergy = 0.0

  init(sampleRate: Double) {
    self.sampleRate = sampleRate
    decimation = max(1, Int((sampleRate / Self.pitchRateHz).rounded()))
    let decRate = sampleRate / Double(decimation)
    minLag = Int(floor(decRate / Self.pitchMaxHz))
    maxLag = Int(ceil(decRate / Self.pitchMinHz))
    window = Int((Self.pitchWindowS * decRate).rounded())
    history = [Double](repeating: 0, count: window + maxLag + 1)
    pending = [Double](
      repeating: 0, count: Int(ceil(sampleRate * Self.frameS / Double(decimation))) + 1)
    base1 = Biquad.highPass(cutoff: Self.baseHz, sampleRate: sampleRate, q: Self.q4a)
    base2 = Biquad.highPass(cutoff: Self.baseHz, sampleRate: sampleRate, q: Self.q4b)
    moving = Biquad.highPass(cutoff: Self.windMinHz, sampleRate: sampleRate, q: Self.q2)
    bandHigh1 = Biquad.highPass(cutoff: Self.pitchLowHz, sampleRate: sampleRate, q: Self.q4a)
    bandHigh2 = Biquad.highPass(cutoff: Self.pitchLowHz, sampleRate: sampleRate, q: Self.q4b)
    bandLow1 = Biquad.lowPass(cutoff: Self.pitchHighHz, sampleRate: sampleRate, q: Self.q4a)
    bandLow2 = Biquad.lowPass(cutoff: Self.pitchHighHz, sampleRate: sampleRate, q: Self.q4b)
    windAttack = exp(-Self.frameS / Self.windAttackS)
    windRelease = exp(-Self.frameS / Self.windReleaseS)
    gainDown = exp(-1 / (Self.gainDownS * sampleRate))
    gainUpVoice = exp(-1 / (Self.gainUpVoiceS * sampleRate))
    gainUp = exp(-1 / (Self.gainUpS * sampleRate))
    holdFrames = Int((Self.voiceHoldS / Self.frameS).rounded())
  }

  /// Procesa en el sitio `count` muestras desde `x`.
  func process(_ x: UnsafeMutablePointer<Float>, count: Int) {
    analyze(x, count: count)
    let total = frameTotal
    let high = frameHigh
    updateVoice()
    let level = count > 0 ? Self.db(total / Double(count)) : -200
    let lowRatio = total > 0 ? 1 - high / total : 0
    updateWind(level: level, lowRatio: lowRatio)
    updateGate(level: level)
    let out = apply(x, count: count)
    frames += 1
    if gate >= Self.windOnAmount {
      windFrames += 1
      inEnergy += total
      outEnergy += out
    }
  }

  /// Primera pasada: paso alto base en el sitio, banda del tono diezmada al
  /// historial y fuerza del tono; deja la energía total y la que queda tras
  /// el paso alto base en `frameTotal` y `frameHigh`.
  private func analyze(_ x: UnsafeMutablePointer<Float>, count: Int) {
    if pending.count < count / decimation + 1 {
      pending = [Double](repeating: 0, count: count / decimation + 1)
    }
    var total = 0.0
    var high = 0.0
    var fresh = 0
    for i in 0..<count {
      let s = Double(x[i])
      total += s * s
      let band = bandLow2.next(bandLow1.next(bandHigh2.next(bandHigh1.next(s))))
      phase += 1
      if phase >= decimation {
        phase = 0
        pending[fresh] = band
        fresh += 1
      }
      let y = base2.next(base1.next(s))
      high += y * y
      x[i] = Float(y)
    }
    if fresh > 0 {
      let keep = history.count - fresh
      for i in 0..<keep { history[i] = history[i + fresh] }
      for i in 0..<fresh { history[keep + i] = pending[i] }
      pitch = pitchStrength()
    }
    frameTotal = total
    frameHigh = high
  }

  /// Hay voz si al menos 3 de los últimos 5 tramos tuvieron tono, o si eso
  /// pasó en los últimos 250 ms; las ventanas con tono sueltas no cuentan.
  private func updateVoice() {
    let mask = (1 << Self.voiceWindowFrames) - 1
    voicedBits = ((voicedBits << 1) | (pitch >= Self.voicedCorr ? 1 : 0)) & mask
    if voicedBits.nonzeroBitCount >= Self.voiceMinFrames {
      hold = holdFrames
    } else if hold > 0 {
      hold -= 1
    }
    voice = hold > 0
  }

  /// Sigue el viento y mueve el paso alto móvil con él.
  private func updateWind(level: Double, lowRatio: Double) {
    let start = voice ? Self.voiceLowStart : Self.lowRatioStart
    let full = voice ? Self.voiceLowFull : Self.lowRatioFull
    let target = level >= Self.minLevelDb ? min(max((lowRatio - start) / (full - start), 0), 1) : 0
    let coef = target > wind ? windAttack : windRelease
    wind = coef * wind + (1 - coef) * target
    cutoff = Self.windMinHz * pow(Self.windMaxHz / Self.windMinHz, wind)
    moving.retune(to: Biquad.highPass(cutoff: cutoff, sampleRate: sampleRate, q: Self.q2))
  }

  /// Cierra la compuerta sin voz, en un tramo sin tono y sobre `gateLevelDb`;
  /// con voz la abre de golpe y en silencio, poco a poco.
  private func updateGate(level: Double) {
    let target = !voice && pitch < Self.voicedCorr && level >= Self.gateLevelDb ? 1.0 : 0.0
    let coef = target > gate ? windAttack : windRelease
    gate = voice ? 0 : coef * gate + (1 - coef) * target
  }

  /// Segunda pasada: paso alto móvil y ganancia suavizada; da la energía de
  /// salida.
  private func apply(_ x: UnsafeMutablePointer<Float>, count: Int) -> Double {
    let goal = voice ? 1 : pow(10, -Self.maxAttDb * gate / 20)
    let up = voice ? gainUpVoice : gainUp
    var out = 0.0
    for i in 0..<count {
      let c = goal < gain ? gainDown : up
      gain = c * gain + (1 - c) * goal
      let y = moving.next(Double(x[i])) * gain
      out += y * y
      x[i] = Float(y)
    }
    return out
  }

  /// Pone a cero la estadística.
  func resetStats() {
    frames = 0
    windFrames = 0
    inEnergy = 0
    outEnergy = 0
  }

  /// Mayor máximo local de la autocorrelación normalizada entre los retardos
  /// de 400 y 80 Hz; 0 sin picos o con poca energía.
  private func pitchStrength() -> Double {
    let end = history.count
    let start = end - window
    var energy = 0.0
    for i in start..<end { energy += history[i] * history[i] }
    if Self.db(energy / Double(window)) < Self.pitchMinDb { return 0 }
    var best = 0.0
    var before = 0.0
    var previous = 0.0
    for lag in (minLag - 1)...maxLag {
      var cross = 0.0
      var lagged = 0.0
      for i in start..<end {
        let b = history[i - lag]
        cross += history[i] * b
        lagged += b * b
      }
      let r = lagged > 0 ? cross / (energy * lagged).squareRoot() : 0
      if lag > minLag, previous >= before, previous >= r, previous > best { best = previous }
      before = previous
      previous = r
    }
    return best
  }

  private static func db(_ meanSquare: Double) -> Double {
    meanSquare <= 0 ? -200 : 10 * log10(meanSquare / (fullScale * fullScale))
  }
}
