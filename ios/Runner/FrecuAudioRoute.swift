import AVFoundation
import Flutter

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
