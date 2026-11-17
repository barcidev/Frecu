import AVFoundation
import Flutter
import WebRTC
import os

/// Recepción del audio que comparte otra persona, por `frecu/share_audio` y
/// `frecu/share_audio/events`.
///
/// La voz de flutter_webrtc sale en mono (VPIO), así que el audio compartido
/// se recibe con una segunda `RTCPeerConnectionFactory`, nativa y de solo
/// recepción, cuyo `RTCAudioDevice` (`StereoPlayoutDevice`) lo reproduce en
/// estéreo con `AVAudioEngine`, dentro de la sesión `playAndRecord` de la voz
/// y sin tocarla. iOS no comparte: `supported` es `false` y los métodos de
/// envío no están implementados.
///
/// Métodos: `createAnswer {peerId, sdp, iceServers, iceTransportPolicy?}`
/// (devuelve la respuesta sin ajustar), `setLocalAnswer {peerId, sdp}` (ya
/// ajustada por Dart), `addIce {peerId, candidate, sdpMid, sdpMLineIndex}`,
/// `closePeer {peerId}`, `setVolume {volume}` (0..1, solo el audio compartido)
/// y `setTone {builtIn, headphones}` (curvas de `ShareAudioEq`). Evento:
/// `{type: ice, peerId, candidate, sdpMid, sdpMLineIndex}`.
final class ShareAudioReceiver: NSObject, FlutterStreamHandler {
  private static let shared = ShareAudioReceiver()

  private let device = StereoPlayoutDevice()
  private lazy var factory = RTCPeerConnectionFactory(
    encoderFactory: nil,
    decoderFactory: nil,
    audioDevice: device
  )
  /// Enlaces por persona que comparte; solo se tocan en el hilo principal.
  private var links: [String: ReceiverLink] = [:]
  private var sink: FlutterEventSink?

  static func install(messenger: FlutterBinaryMessenger) {
    FlutterMethodChannel(name: "frecu/share_audio", binaryMessenger: messenger)
      .setMethodCallHandler { call, result in shared.handle(call, result) }
    FlutterEventChannel(name: "frecu/share_audio/events", binaryMessenger: messenger)
      .setStreamHandler(shared)
  }

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let args = Arguments(call.arguments)
    switch call.method {
    case "supported":
      result(false)
    case "createAnswer":
      createAnswer(args, result: result)
    case "setLocalAnswer":
      setLocalAnswer(peerId: args.peerId, sdp: args.sdp, result: result)
    case "addIce":
      addIce(args)
      result(nil)
    case "closePeer":
      links.removeValue(forKey: args.peerId)?.close()
      result(nil)
    case "setVolume":
      device.volume = args.volume
      result(nil)
    case "setTone":
      let map = call.arguments as? [String: Any]
      guard let builtIn = ToneCurve.parse(map?["builtIn"]),
        let headphones = ToneCurve.parse(map?["headphones"])
      else {
        result(FlutterError(code: "bad_args", message: "setTone", details: nil))
        return
      }
      device.eq.setTone(builtIn: builtIn, headphones: headphones)
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func createAnswer(_ args: Arguments, result: @escaping FlutterResult) {
    let peerId = args.peerId
    links.removeValue(forKey: peerId)?.close()
    let config = Self.configuration(args)
    let link = ReceiverLink(peerId: peerId) { [weak self] candidate in
      DispatchQueue.main.async { self?.emitIce(peerId: peerId, candidate) }
    }
    guard
      let connection = factory.peerConnection(
        with: config,
        constraints: RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil),
        delegate: link
      )
    else {
      result(FlutterError(code: "failed", message: "peerConnection", details: nil))
      return
    }
    link.connection = connection
    links[peerId] = link
    let remote = RTCSessionDescription(type: .offer, sdp: args.sdp)
    connection.setRemoteDescription(remote) { [weak self] error in
      DispatchQueue.main.async {
        guard let self, self.links[peerId] === link else { return }
        if let error {
          result(Self.failure(error))
          return
        }
        link.remoteSet()
        Self.answer(connection, result: result)
      }
    }
  }

  /// Crea la respuesta y la devuelve sin ajustar: Dart la afina y la pone
  /// con `setLocalAnswer`.
  private static func answer(_ connection: RTCPeerConnection, result: @escaping FlutterResult) {
    let constraints = RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil)
    connection.answer(for: constraints) { answer, error in
      DispatchQueue.main.async {
        if let answer {
          result(answer.sdp)
        } else {
          result(failure(error))
        }
      }
    }
  }

  private static func failure(_ error: Error?) -> FlutterError {
    FlutterError(code: "failed", message: error?.localizedDescription ?? "failed", details: nil)
  }

  private func setLocalAnswer(peerId: String, sdp: String, result: @escaping FlutterResult) {
    guard let connection = links[peerId]?.connection else {
      result(FlutterError(code: "failed", message: "no peer \(peerId)", details: nil))
      return
    }
    let answer = RTCSessionDescription(type: .answer, sdp: sdp)
    connection.setLocalDescription(answer) { error in
      DispatchQueue.main.async {
        if let error {
          result(FlutterError(code: "failed", message: error.localizedDescription, details: nil))
        } else {
          result(nil)
        }
      }
    }
  }

  private func addIce(_ args: Arguments) {
    guard let link = links[args.peerId], let candidate = args.candidate else { return }
    link.add(candidate)
  }

  private func emitIce(peerId: String, _ candidate: RTCIceCandidate) {
    guard links[peerId] != nil else { return }
    sink?([
      "type": "ice",
      "peerId": peerId,
      "candidate": candidate.sdp,
      "sdpMid": candidate.sdpMid as Any,
      "sdpMLineIndex": Int(candidate.sdpMLineIndex),
    ])
  }

  /// Construye la configuración ICE de recepción a partir de los argumentos
  /// del canal; `iceTransportPolicy == "relay"` fuerza solo relevo TURN.
  static func configuration(_ raw: Any?) -> RTCConfiguration {
    configuration(Arguments(raw))
  }

  private static func configuration(_ args: Arguments) -> RTCConfiguration {
    let config = RTCConfiguration()
    config.sdpSemantics = .unifiedPlan
    config.iceServers = args.iceServers.compactMap(iceServer)
    if args.iceTransportPolicy == "relay" {
      config.iceTransportPolicy = .relay
    }
    return config
  }

  /// `{urls, username?, credential?}`; `urls` puede ser un texto o una lista.
  private static func iceServer(_ map: [String: Any]) -> RTCIceServer? {
    let urls: [String]
    if let list = map["urls"] as? [String] {
      urls = list
    } else if let one = map["urls"] as? String {
      urls = [one]
    } else {
      return nil
    }
    guard !urls.isEmpty else { return nil }
    return RTCIceServer(
      urlStrings: urls,
      username: map["username"] as? String,
      credential: map["credential"] as? String
    )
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

/// Argumentos de una llamada del canal.
private struct Arguments {
  private let map: [String: Any]

  init(_ raw: Any?) {
    map = raw as? [String: Any] ?? [:]
  }

  var peerId: String { map["peerId"] as? String ?? "" }
  var sdp: String { map["sdp"] as? String ?? "" }
  var iceServers: [[String: Any]] { map["iceServers"] as? [[String: Any]] ?? [] }
  var iceTransportPolicy: String? { map["iceTransportPolicy"] as? String }
  var volume: Float { Float((map["volume"] as? NSNumber)?.doubleValue ?? 1) }

  var candidate: RTCIceCandidate? {
    guard let sdp = map["candidate"] as? String else { return nil }
    return RTCIceCandidate(
      sdp: sdp,
      sdpMLineIndex: Int32((map["sdpMLineIndex"] as? NSNumber)?.intValue ?? 0),
      sdpMid: map["sdpMid"] as? String
    )
  }
}

/// Un enlace de solo recepción con quien comparte. Guarda los candidatos que
/// llegan antes de la oferta remota y los aplica al ponerla.
private final class ReceiverLink: NSObject, RTCPeerConnectionDelegate {
  let peerId: String
  var connection: RTCPeerConnection?
  private let onIce: (RTCIceCandidate) -> Void
  private var pending: [RTCIceCandidate] = []
  private var hasRemote = false

  init(peerId: String, onIce: @escaping (RTCIceCandidate) -> Void) {
    self.peerId = peerId
    self.onIce = onIce
  }

  /// Solo en el hilo principal.
  func add(_ candidate: RTCIceCandidate) {
    guard hasRemote, let connection else {
      pending.append(candidate)
      return
    }
    let peerId = self.peerId
    connection.add(candidate) { error in
      guard let error else { return }
      shareAudioLog.error(
        "No se añadió un candidato ICE de \(peerId, privacy: .public): \(error.localizedDescription, privacy: .public)"
      )
    }
  }

  /// Solo en el hilo principal.
  func remoteSet() {
    hasRemote = true
    let queued = pending
    pending = []
    for candidate in queued { add(candidate) }
  }

  func close() {
    connection?.close()
    connection = nil
    pending = []
  }

  func peerConnection(_ peerConnection: RTCPeerConnection, didGenerate candidate: RTCIceCandidate) {
    onIce(candidate)
  }

  func peerConnection(
    _ peerConnection: RTCPeerConnection, didChange stateChanged: RTCSignalingState
  ) {}
  func peerConnection(_ peerConnection: RTCPeerConnection, didAdd stream: RTCMediaStream) {}
  func peerConnection(_ peerConnection: RTCPeerConnection, didRemove stream: RTCMediaStream) {}
  func peerConnectionShouldNegotiate(_ peerConnection: RTCPeerConnection) {}
  func peerConnection(
    _ peerConnection: RTCPeerConnection, didChange newState: RTCIceConnectionState
  ) {}
  func peerConnection(
    _ peerConnection: RTCPeerConnection, didChange newState: RTCIceGatheringState
  ) {}
  func peerConnection(
    _ peerConnection: RTCPeerConnection, didRemove candidates: [RTCIceCandidate]
  ) {}
  func peerConnection(_ peerConnection: RTCPeerConnection, didOpen dataChannel: RTCDataChannel) {}
}
