import AVFoundation
import AudioToolbox
import Flutter
import UIKit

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
