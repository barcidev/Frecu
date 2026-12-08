import Flutter
import NetworkExtension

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
