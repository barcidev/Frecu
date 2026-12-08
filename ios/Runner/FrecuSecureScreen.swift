import Flutter
import UIKit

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
