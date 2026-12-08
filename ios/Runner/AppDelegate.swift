import AVFoundation
import AudioToolbox
import Flutter
import NetworkExtension
import UIKit
import WebRTC
import flutter_webrtc

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "FrecuHaptics") {
      FrecuHaptics.install(messenger: registrar.messenger())
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "FrecuProximity") {
      FrecuProximity.install(messenger: registrar.messenger())
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "FrecuWindFilter") {
      WindFilter.install(messenger: registrar.messenger())
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "FrecuWifi") {
      FrecuWifi.install(messenger: registrar.messenger())
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "FrecuAudioRoute") {
      FrecuAudioRoute.install(messenger: registrar.messenger())
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "FrecuShareAudio") {
      ShareAudioReceiver.install(messenger: registrar.messenger())
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "FrecuSecureScreen") {
      FrecuSecureScreen.install(messenger: registrar.messenger())
    }
  }
}

/// Pantalla protegida por `frecu/secure_screen`. iOS no deja impedir las
/// capturas (`setSecure` no hace nada): `frecu/secure_screen/captured` avisa
/// con `true` mientras la pantalla se graba o se duplica (`isCaptured`), para
/// ocultar el QR de la invitación, y con `false` al terminar.
final class FrecuSecureScreen: NSObject, FlutterStreamHandler {
  private static let shared = FrecuSecureScreen()
  private var sink: FlutterEventSink?

  static func install(messenger: FlutterBinaryMessenger) {
    FlutterMethodChannel(name: "frecu/secure_screen", binaryMessenger: messenger)
      .setMethodCallHandler { call, result in
        guard call.method == "setSecure" else { return result(FlutterMethodNotImplemented) }
        result(nil)
      }
    FlutterEventChannel(name: "frecu/secure_screen/captured", binaryMessenger: messenger)
      .setStreamHandler(shared)
  }

  private var isCaptured: Bool {
    let screens = UIApplication.shared.connectedScenes
      .compactMap { ($0 as? UIWindowScene)?.screen }
    return screens.contains { $0.isCaptured }
  }

  @objc private func changed() {
    sink?(isCaptured)
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink)
    -> FlutterError?
  {
    sink = events
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(changed),
      name: UIScreen.capturedDidChangeNotification,
      object: nil
    )
    events(isCaptured)
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    NotificationCenter.default.removeObserver(
      self, name: UIScreen.capturedDidChangeNotification, object: nil)
    sink = nil
    return nil
  }
}

/// Dispositivos de audio en uso por `frecu/audio_route` (`devices`), para el
/// registro de diagnóstico: `{in, out}` de `currentRoute` como `tipo` o
/// `tipo:nombre` unidos con `+` (de los Bluetooth solo el tipo: su nombre
/// puede ser personal). `setRoute` es solo de Android.
enum FrecuAudioRoute {
  static func install(messenger: FlutterBinaryMessenger) {
    FlutterMethodChannel(name: "frecu/audio_route", binaryMessenger: messenger)
      .setMethodCallHandler { call, result in
        guard call.method == "devices" else { return result(FlutterMethodNotImplemented) }
        let route = AVAudioSession.sharedInstance().currentRoute
        result(["in": describe(route.inputs), "out": describe(route.outputs)])
      }
  }

  private static func describe(_ ports: [AVAudioSessionPortDescription]) -> String? {
    let bluetooth: Set<AVAudioSession.Port> = [.bluetoothHFP, .bluetoothA2DP, .bluetoothLE]
    let names = ports.map { port in
      bluetooth.contains(port.portType)
        ? port.portType.rawValue : "\(port.portType.rawValue):\(port.portName)"
    }
    return names.isEmpty ? nil : names.joined(separator: "+")
  }
}

/// Conexión del invitado a la red de la frecu por el canal `frecu/wifi`.
///
/// `join` conecta a la red con `NEHotspotConfiguration` (el sistema pide
/// confirmar) y sin `joinOnce`, que la soltaría con la app en segundo plano o
/// la pantalla apagada. `release` olvida la red que conectó la app, y el
/// teléfono vuelve a su Wi-Fi. En iOS la app no tiene que atarse a la red:
/// `route` responde que no.
///
/// Errores de `join`: `declined` (se canceló el aviso) o `failed`. Que el
/// teléfono ya estuviera en esa red cuenta como conectado.
enum FrecuWifi {
  /// Red que conectó la app; solo esa se olvida al salir de la frecu.
  private static var joinedSSID: String?

  static func install(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "frecu/wifi", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      let arguments = call.arguments as? [String: Any]
      switch call.method {
      case "route":
        result(false)
      case "join":
        join(
          ssid: arguments?["ssid"] as? String,
          passphrase: arguments?["passphrase"] as? String,
          result: result
        )
      case "release":
        release()
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private static func join(ssid: String?, passphrase: String?, result: @escaping FlutterResult) {
    guard let ssid, !ssid.isEmpty else {
      result(FlutterError(code: "failed", message: "no ssid", details: nil))
      return
    }
    let configuration: NEHotspotConfiguration
    if let passphrase, !passphrase.isEmpty {
      configuration = NEHotspotConfiguration(ssid: ssid, passphrase: passphrase, isWEP: false)
    } else {
      configuration = NEHotspotConfiguration(ssid: ssid)
    }
    configuration.joinOnce = false
    NEHotspotConfigurationManager.shared.apply(configuration) { error in
      DispatchQueue.main.async {
        guard let error = error as NSError? else {
          joinedSSID = ssid
          result(nil)
          return
        }
        if error.domain == NEHotspotConfigurationErrorDomain {
          switch NEHotspotConfigurationError(rawValue: error.code) {
          case .alreadyAssociated:
            result(nil)
            return
          case .userDenied:
            result(FlutterError(code: "declined", message: nil, details: nil))
            return
          default:
            break
          }
        }
        result(FlutterError(code: "failed", message: error.localizedDescription, details: nil))
      }
    }
  }

  private static func release() {
    guard let ssid = joinedSSID else { return }
    joinedSSID = nil
    NEHotspotConfigurationManager.shared.removeConfiguration(forSSID: ssid)
  }
}

/// Permiso de vibrar y sonar con el micrófono abierto, fijado una vez por
/// sesión de audio: pedirlo llama al servidor de audio, y hacerlo en cada
/// vibración ocupaba el hilo principal. Se vuelve a pedir cuando la sesión
/// cambia de categoría, se interrumpe o se reinician los servicios de medios.
final class HapticsDuringRecording {
  private let center: NotificationCenter
  private let apply: () throws -> Void
  private let lock = NSLock()
  private var observers: [NSObjectProtocol] = []
  /// Sube con cada sesión de audio nueva; bajo `lock`.
  private var session = 0
  /// Sesión en la que se fijó el permiso; bajo `lock`.
  private var appliedIn: Int?

  init(
    center: NotificationCenter = .default,
    apply: @escaping () throws -> Void = {
      try AVAudioSession.sharedInstance().setAllowHapticsAndSystemSoundsDuringRecording(true)
    }
  ) {
    self.center = center
    self.apply = apply
    let categoryChange = AVAudioSession.RouteChangeReason.categoryChange.rawValue
    observers = [
      center.addObserver(
        forName: AVAudioSession.routeChangeNotification, object: nil, queue: nil
      ) { [weak self] note in
        let reason = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
        if reason == categoryChange { self?.newSession() }
      },
      center.addObserver(
        forName: AVAudioSession.interruptionNotification, object: nil, queue: nil
      ) { [weak self] _ in self?.newSession() },
      center.addObserver(
        forName: AVAudioSession.mediaServicesWereResetNotification, object: nil, queue: nil
      ) { [weak self] _ in self?.newSession() },
    ]
  }

  deinit {
    for observer in observers { center.removeObserver(observer) }
  }

  /// Fija el permiso si esta sesión de audio aún no lo tiene. Si falla, iOS
  /// calla esta vibración y la siguiente lo reintenta.
  func ensure() {
    guard let current = locked({ appliedIn == session ? nil : session }) else { return }
    do { try apply() } catch { return }
    locked { appliedIn = current }
  }

  private func newSession() {
    locked { session += 1 }
  }

  private func locked<T>(_ body: () -> T) -> T {
    lock.lock()
    defer { lock.unlock() }
    return body()
  }
}

/// Vibración de la frecu por el canal `frecu/haptics`.
///
/// Con el micrófono abierto iOS calla la vibración, así que antes de vibrar
/// se permite durante la grabación (`HapticsDuringRecording`, una vez por
/// sesión de audio). Con la app al frente los toques cortos
/// usan el motor háptico; en segundo plano, y para los avisos fuertes, la
/// vibración del sistema, que sí suena con la pantalla apagada mientras la
/// sesión de audio sigue activa.
enum FrecuHaptics {
  private static let permission = HapticsDuringRecording()

  static func install(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "frecu/haptics", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "play", let pattern = call.arguments as? String else {
        result(FlutterMethodNotImplemented)
        return
      }
      play(pattern)
      result(nil)
    }
  }

  private static func play(_ pattern: String) {
    permission.ensure()
    let active = UIApplication.shared.applicationState == .active
    switch pattern {
    case "tick" where active:
      UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    case "talk" where active:
      UINotificationFeedbackGenerator().notificationOccurred(.success)
    case "alert" where active:
      UINotificationFeedbackGenerator().notificationOccurred(.warning)
    case "sos":
      vibrate(times: 3)
    case "tick", "talk", "alert":
      vibrate(times: 1)
    default:
      break
    }
  }

  /// Vibración del sistema [times] veces, separadas lo justo para notarlas.
  private static func vibrate(times: Int) {
    for i in 0..<times {
      DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(600 * i)) {
        AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
      }
    }
  }
}

/// Sensor de proximidad por `frecu/proximity` (activar) y
/// `frecu/proximity/events` (`true` cerca, `false` lejos). Con el sensor
/// activado iOS apaga la pantalla sola al acercar el teléfono a la oreja.
final class FrecuProximity: NSObject, FlutterStreamHandler {
  private static let shared = FrecuProximity()
  private var sink: FlutterEventSink?

  static func install(messenger: FlutterBinaryMessenger) {
    FlutterMethodChannel(name: "frecu/proximity", binaryMessenger: messenger)
      .setMethodCallHandler { call, result in
        guard call.method == "setEnabled" else {
          result(FlutterMethodNotImplemented)
          return
        }
        result(shared.setEnabled(call.arguments as? Bool ?? false))
      }
    FlutterEventChannel(name: "frecu/proximity/events", binaryMessenger: messenger)
      .setStreamHandler(shared)
  }

  /// Activa o desactiva el sensor; devuelve si el teléfono tiene uno.
  private func setEnabled(_ on: Bool) -> Bool {
    let device = UIDevice.current
    let center = NotificationCenter.default
    if on {
      device.isProximityMonitoringEnabled = true
      guard device.isProximityMonitoringEnabled else { return false }
      center.addObserver(
        self,
        selector: #selector(changed),
        name: UIDevice.proximityStateDidChangeNotification,
        object: device
      )
    } else {
      center.removeObserver(self, name: UIDevice.proximityStateDidChangeNotification, object: device)
      device.isProximityMonitoringEnabled = false
    }
    return true
  }

  @objc private func changed() {
    sink?(UIDevice.current.proximityState)
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink)
    -> FlutterError?
  {
    sink = events
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    sink = nil
    return nil
  }
}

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
