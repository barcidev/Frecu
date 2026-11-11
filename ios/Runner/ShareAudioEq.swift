import AVFoundation
import os

/// Salida por la que suena el audio compartido: la del teléfono (altavoz o
/// auricular, o aún desconocida) o cualquier otra (cable, Bluetooth, USB…).
enum SharedAudioOutput {
  case builtIn, headphones

  /// La de la ruta actual de la sesión. No se llama en el hilo de render.
  static func current() -> SharedAudioOutput {
    let outputs = AVAudioSession.sharedInstance().currentRoute.outputs
    let builtIn = outputs.allSatisfy {
      $0.portType == .builtInSpeaker || $0.portType == .builtInReceiver
    }
    return builtIn ? .builtIn : .headphones
  }
}

/// Un filtro de la curva: parámetros, no coeficientes.
struct ToneBand: Equatable {
  var kind: BiquadKind
  var hz: Double
  var q: Double
  var db: Double
}

/// Curva de `setTone`: `{preGainDb, bands: [{filter, hz, q, db}]}`.
struct ToneCurve {
  static let maxBands = 8

  var preGainDb: Double
  var bands: [ToneBand]

  /// `nil` si el mapa no es una curva válida.
  static func parse(_ raw: Any?) -> ToneCurve? {
    guard let map = raw as? [String: Any],
      let preGain = (map["preGainDb"] as? NSNumber)?.doubleValue,
      let list = map["bands"] as? [[String: Any]],
      list.count <= maxBands
    else { return nil }
    var bands: [ToneBand] = []
    for item in list {
      guard let kind = kind(item["filter"] as? String),
        let hz = (item["hz"] as? NSNumber)?.doubleValue, hz > 0,
        let q = (item["q"] as? NSNumber)?.doubleValue, q > 0,
        let db = (item["db"] as? NSNumber)?.doubleValue
      else { return nil }
      bands.append(ToneBand(kind: kind, hz: hz, q: q, db: db))
    }
    return ToneCurve(preGainDb: preGain, bands: bands)
  }

  private static func kind(_ name: String?) -> BiquadKind? {
    switch name {
    case "highPass": return .highPass
    case "lowShelf": return .lowShelf
    case "peaking": return .peaking
    case "highShelf": return .highShelf
    default: return nil
    }
  }
}

/// Ecualizador estéreo del audio compartido, en el render y antes del nodo:
/// pre-ganancia → filtros RBJ por canal → limitador suave enlazado (umbral
/// −3 dBFS, techo −1 dBFS, escala ±1). Usa la curva de la salida actual y,
/// cada 128 muestras, acerca sus parámetros al objetivo con una constante de
/// 50 ms (dB y Q en lineal, frecuencia en escala logarítmica) y re-sintoniza
/// los filtros conservando su estado, así que no hace clic al cambiar de
/// salida o de volumen. La primera curva entra sin transición; antes de ella
/// solo actúa el limitador.
///
/// Las curvas y la salida se escriben bajo un `os_unfair_lock`; el render
/// solo lo intenta con `trylock` y, si está ocupado, sigue con lo que tenía.
/// Toda la memoria se reserva en `init`: el render no asigna ni espera.
final class ShareAudioEq {
  private static let block = 128
  private static let smoothing = 0.050
  private static let maxBands = ToneCurve.maxBands

  private let sampleRate: Double
  private let lock: UnsafeMutablePointer<os_unfair_lock>

  // Compartido, bajo `lock`.
  private let pendingBuiltIn: UnsafeMutablePointer<ToneBand>
  private let pendingHeadphones: UnsafeMutablePointer<ToneBand>
  private var pendingBuiltInCount = 0
  private var pendingHeadphonesCount = 0
  private var pendingBuiltInGain = 0.0
  private var pendingHeadphonesGain = 0.0
  private var pendingVersion = 0
  private var pendingOutput = SharedAudioOutput.builtIn

  // Solo en el hilo de render.
  private var seenVersion = 0
  private var seenOutput = SharedAudioOutput.builtIn
  private var hasCurve = false
  private var settled = true
  private let target: UnsafeMutablePointer<ToneBand>
  private var targetCount = 0
  private var targetGainDb = 0.0
  private let current: UnsafeMutablePointer<ToneBand>
  private var count = 0
  private var gainDb = 0.0
  private let left: UnsafeMutablePointer<Biquad>
  private let right: UnsafeMutablePointer<Biquad>
  private var limiter: SoftLimiter

  init(sampleRate: Double) {
    self.sampleRate = sampleRate
    lock = .allocate(capacity: 1)
    lock.initialize(to: os_unfair_lock())
    let empty = ToneBand(kind: .peaking, hz: 1000, q: 1, db: 0)
    let flat = Biquad(b0: 1, b1: 0, b2: 0, a1: 0, a2: 0)
    pendingBuiltIn = Self.buffer(empty)
    pendingHeadphones = Self.buffer(empty)
    target = Self.buffer(empty)
    current = Self.buffer(empty)
    left = Self.buffer(flat)
    right = Self.buffer(flat)
    limiter = SoftLimiter(sampleRate: sampleRate, fullScale: 1, thresholdDb: -3, ceilingDb: -1)
  }

  deinit {
    for pointer in [pendingBuiltIn, pendingHeadphones, target, current] {
      pointer.deinitialize(count: Self.maxBands)
      pointer.deallocate()
    }
    for pointer in [left, right] {
      pointer.deinitialize(count: Self.maxBands)
      pointer.deallocate()
    }
    lock.deinitialize(count: 1)
    lock.deallocate()
  }

  /// Guarda las dos curvas; el render toma la de su salida en el próximo tramo.
  func setTone(builtIn: ToneCurve, headphones: ToneCurve) {
    os_unfair_lock_lock(lock)
    pendingBuiltInCount = Self.copy(builtIn.bands, into: pendingBuiltIn)
    pendingHeadphonesCount = Self.copy(headphones.bands, into: pendingHeadphones)
    pendingBuiltInGain = builtIn.preGainDb
    pendingHeadphonesGain = headphones.preGainDb
    pendingVersion += 1
    os_unfair_lock_unlock(lock)
  }

  func setOutput(_ output: SharedAudioOutput) {
    os_unfair_lock_lock(lock)
    pendingOutput = output
    os_unfair_lock_unlock(lock)
  }

  /// En el hilo de render: ecualiza y limita `frames` muestras de cada canal.
  func process(left l: UnsafeMutablePointer<Float>, right r: UnsafeMutablePointer<Float>, frames: Int) {
    sync()
    var start = 0
    while start < frames {
      let n = min(Self.block, frames - start)
      if hasCurve, !settled { glide(seconds: Double(n) / sampleRate) }
      let preGain = hasCurve ? pow(10, gainDb / 20) : 1
      for i in start..<(start + n) {
        var x = Double(l[i]) * preGain
        var y = Double(r[i]) * preGain
        for b in 0..<count {
          x = left[b].next(x)
          y = right[b].next(y)
        }
        let g = limiter.gain(max(abs(x), abs(y)))
        l[i] = Float(limiter.fold(x * g))
        r[i] = Float(limiter.fold(y * g))
      }
      start += n
    }
  }

  /// Toma el objetivo nuevo si cambió la curva o la salida, sin esperar.
  private func sync() {
    guard os_unfair_lock_trylock(lock) else { return }
    if pendingVersion != seenVersion || pendingOutput != seenOutput {
      seenVersion = pendingVersion
      seenOutput = pendingOutput
      let headphones = pendingOutput == .headphones
      targetCount = headphones ? pendingHeadphonesCount : pendingBuiltInCount
      targetGainDb = headphones ? pendingHeadphonesGain : pendingBuiltInGain
      target.update(from: headphones ? pendingHeadphones : pendingBuiltIn, count: targetCount)
      os_unfair_lock_unlock(lock)
      retarget()
      return
    }
    os_unfair_lock_unlock(lock)
  }

  /// La primera curva, o una con otros filtros, se aplica de inmediato.
  private func retarget() {
    guard seenVersion > 0 else { return }
    var sameShape = hasCurve && targetCount == count
    if sameShape {
      for b in 0..<count where current[b].kind != target[b].kind {
        sameShape = false
        break
      }
    }
    if sameShape {
      settled = false
      return
    }
    count = targetCount
    gainDb = targetGainDb
    current.update(from: target, count: count)
    for b in 0..<count {
      let fresh = biquad(current[b])
      left[b] = fresh
      right[b] = fresh
    }
    hasCurve = true
    settled = true
  }

  /// Acerca cada parámetro al objetivo y re-sintoniza los filtros.
  private func glide(seconds: Double) {
    let k = 1 - exp(-seconds / Self.smoothing)
    var done = true
    gainDb = Self.approach(gainDb, targetGainDb, k, epsilon: 0.01, done: &done)
    for b in 0..<count {
      var band = current[b]
      let goal = target[b]
      band.db = Self.approach(band.db, goal.db, k, epsilon: 0.01, done: &done)
      band.q = Self.approach(band.q, goal.q, k, epsilon: 0.001, done: &done)
      band.hz = exp(Self.approach(log(band.hz), log(goal.hz), k, epsilon: 0.0005, done: &done))
      if band != current[b] {
        current[b] = band
        let tuned = biquad(band)
        left[b].retune(to: tuned)
        right[b].retune(to: tuned)
      }
    }
    settled = done
  }

  private func biquad(_ band: ToneBand) -> Biquad {
    Biquad.make(band.kind, hz: band.hz, sampleRate: sampleRate, q: band.q, gainDb: band.db)
  }

  /// Un paso hacia `goal`; si queda a menos de `epsilon`, llega.
  private static func approach(
    _ value: Double, _ goal: Double, _ k: Double, epsilon: Double, done: inout Bool
  ) -> Double {
    let next = value + (goal - value) * k
    if abs(goal - next) < epsilon { return goal }
    done = false
    return next
  }

  private static func copy(_ bands: [ToneBand], into buffer: UnsafeMutablePointer<ToneBand>) -> Int {
    let n = min(bands.count, maxBands)
    for i in 0..<n { buffer[i] = bands[i] }
    return n
  }

  private static func buffer<T>(_ value: T) -> UnsafeMutablePointer<T> {
    let pointer = UnsafeMutablePointer<T>.allocate(capacity: maxBands)
    pointer.initialize(repeating: value, count: maxBands)
    return pointer
  }
}
