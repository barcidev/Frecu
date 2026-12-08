import AVFoundation
import Flutter
import WebRTC
import flutter_webrtc

/// Cadena del micrófono por `frecu/wind_filter`, después del procesado de
/// WebRTC: `WindSuppressor` contra el viento y el soplido (solo si está
/// encendido) y luego `VoiceEq`, que ecualiza la voz y la limita.
/// `setEnabled` engancha la cadena la primera vez y desde ahí solo enciende
/// o apaga el supresor; la ecualización queda siempre activa. `stats`
/// devuelve y pone a cero la estadística del supresor para el diagnóstico.
final class WindFilter: NSObject, ExternalAudioProcessingDelegate {
  private static let shared = WindFilter()

  private let lock = NSLock()
  private var suppressor: WindSuppressor?
  private var eq: VoiceEq?
  private var sampleRate = 0.0
  private var enabled = false
  private var attached = false

  static func install(messenger: FlutterBinaryMessenger) {
    FlutterMethodChannel(name: "frecu/wind_filter", binaryMessenger: messenger)
      .setMethodCallHandler { call, result in
        switch call.method {
        case "setEnabled": result(shared.setEnabled(call.arguments as? Bool ?? false))
        case "stats": result(shared.stats())
        // iOS no tiene la captura de depuración: sin eventos, sin error.
        case "captureEvent": result(nil)
        default: result(FlutterMethodNotImplemented)
        }
      }
  }

  private func setEnabled(_ on: Bool) -> Bool {
    lock.lock()
    if on != enabled {
      enabled = on
      // Al volver a encender, el supresor arranca sin memoria vieja.
      if on, sampleRate > 0 { suppressor = WindSuppressor(sampleRate: sampleRate) }
    }
    let attach = !attached
    attached = true
    lock.unlock()
    if attach {
      AudioManager.sharedInstance().capturePostProcessingAdapter.addProcessing(self)
    }
    return true
  }

  /// Tramos, tramos con viento y energía en estos desde la última lectura.
  private func stats() -> [String: Any] {
    lock.lock()
    defer { lock.unlock() }
    let w = suppressor
    let result: [String: Any] = [
      "frames": enabled ? (w?.frames ?? 0) : 0,
      "windFrames": w?.windFrames ?? 0,
      "inEnergy": w?.inEnergy ?? 0.0,
      "outEnergy": w?.outEnergy ?? 0.0,
    ]
    w?.resetStats()
    return result
  }

  func audioProcessingInitialize(withSampleRate sampleRateHz: Int, channels: Int) {
    configure(Double(sampleRateHz))
  }

  func audioProcessingProcess(_ audioBuffer: RTCAudioBuffer) {
    lock.lock()
    defer { lock.unlock() }
    // Cada tramo son 10 ms: la frecuencia sale de su largo.
    let rate = Double(audioBuffer.frames) * 100
    if rate != sampleRate { configureLocked(rate) }
    guard var voice = eq, audioBuffer.channels > 0 else { return }
    let samples = audioBuffer.rawBuffer(forChannel: 0)
    if enabled { suppressor?.process(samples, count: audioBuffer.frames) }
    for i in 0..<audioBuffer.frames {
      samples[i] = Float(voice.next(Double(samples[i])))
    }
    eq = voice
  }

  func audioProcessingRelease() {}

  private func configure(_ rate: Double) {
    lock.lock()
    defer { lock.unlock() }
    configureLocked(rate)
  }

  private func configureLocked(_ rate: Double) {
    guard rate > 0 else { return }
    sampleRate = rate
    suppressor = WindSuppressor(sampleRate: rate)
    eq = VoiceEq(sampleRate: rate)
  }
}

/// Ecualización de la voz que sale: corte de −2,5 dB a 300 Hz (Q 1) contra el
/// sonido de caja, realce de +3,5 dB a 3 kHz (Q 0,9) para las consonantes y un
/// limitador suave. Las muestras vienen a escala de 16 bits (±32768).
fileprivate struct VoiceEq {
  private var boxCut: Biquad
  private var presence: Biquad
  private var limiter: SoftLimiter

  init(sampleRate: Double) {
    boxCut = Biquad.peaking(center: 300, sampleRate: sampleRate, q: 1, gainDb: -2.5)
    presence = Biquad.peaking(center: 3000, sampleRate: sampleRate, q: 0.9, gainDb: 3.5)
    limiter = SoftLimiter(
      sampleRate: sampleRate, fullScale: 32768, thresholdDb: -3, ceilingDb: -0.3)
  }

  mutating func next(_ x: Double) -> Double {
    let y = presence.next(boxCut.next(x))
    return limiter.fold(y * limiter.gain(abs(y)))
  }
}
