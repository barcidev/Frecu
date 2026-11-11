import AVFoundation
import Flutter
import WebRTC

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
/// Métodos: `createAnswer {peerId, sdp, iceServers}` (devuelve la respuesta
/// sin ajustar), `setLocalAnswer {peerId, sdp}` (ya ajustada por Dart),
/// `addIce {peerId, candidate, sdpMid, sdpMLineIndex}`, `closePeer {peerId}`,
/// `setVolume {volume}` (0..1, solo el audio compartido) y
/// `setTone {builtIn, headphones}` (curvas de `ShareAudioEq`). Evento:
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
    let config = RTCConfiguration()
    config.sdpSemantics = .unifiedPlan
    config.iceServers = args.iceServers.compactMap(Self.iceServer)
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
    connection.add(candidate) { _ in }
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

/// `RTCAudioDevice` de solo reproducción: pide a WebRTC tramos estéreo en
/// Int16 intercalado a 48 kHz y los reproduce con un `AVAudioSourceNode` en un
/// `AVAudioEngine` propio. No graba ni abre el micrófono, y no cambia la
/// categoría de la sesión ni la activa: sale por la sesión de la voz. En el
/// render, antes del nodo, `eq` aplica la curva de la salida real y el
/// limitador; la salida se lee al crearlo y con cada cambio de ruta.
private final class StereoPlayoutDevice: NSObject, RTCAudioDevice {
  private static let sampleRate = 48_000.0
  private static let channels = 2

  let eq = ShareAudioEq(sampleRate: StereoPlayoutDevice.sampleRate)
  private var routeObserver: NSObjectProtocol?

  private let lock = NSLock()
  private var delegate: RTCAudioDeviceDelegate?
  private var engine: AVAudioEngine?
  private var node: AVAudioSourceNode?
  private var renderer: PlayoutRenderer?
  private var observer: NSObjectProtocol?
  private var playing = false
  private var gain: Float = 1

  /// Ganancia del audio compartido (0..1), solo en este teléfono.
  var volume: Float {
    get {
      lock.lock()
      defer { lock.unlock() }
      return gain
    }
    set {
      let value = min(max(newValue, 0), 1)
      lock.lock()
      gain = value
      let current = node
      lock.unlock()
      current?.volume = value
    }
  }

  override init() {
    super.init()
    eq.setOutput(SharedAudioOutput.current())
    routeObserver = NotificationCenter.default.addObserver(
      forName: AVAudioSession.routeChangeNotification,
      object: nil,
      queue: nil
    ) { [weak self] _ in self?.eq.setOutput(SharedAudioOutput.current()) }
  }

  deinit {
    if let routeObserver { NotificationCenter.default.removeObserver(routeObserver) }
  }

  var deviceInputSampleRate: Double { Self.sampleRate }
  var inputIOBufferDuration: TimeInterval { 0.01 }
  var inputNumberOfChannels: Int { 1 }
  var inputLatency: TimeInterval { 0 }
  var deviceOutputSampleRate: Double { Self.sampleRate }
  var outputIOBufferDuration: TimeInterval { AVAudioSession.sharedInstance().ioBufferDuration }
  var outputNumberOfChannels: Int { Self.channels }
  var outputLatency: TimeInterval { AVAudioSession.sharedInstance().outputLatency }

  var isInitialized: Bool { locked { delegate != nil } }
  var isPlayoutInitialized: Bool { locked { engine != nil } }
  var isPlaying: Bool { locked { playing } }
  var isRecordingInitialized: Bool { false }
  var isRecording: Bool { false }

  func initialize(with delegate: RTCAudioDeviceDelegate) -> Bool {
    locked { self.delegate = delegate }
    return true
  }

  func terminateDevice() -> Bool {
    _ = stopPlayout()
    teardown()
    locked { delegate = nil }
    return true
  }

  func initializePlayout() -> Bool {
    if isPlayoutInitialized { return true }
    guard let delegate = locked({ delegate }) else { return false }
    guard
      let format = AVAudioFormat(
        standardFormatWithSampleRate: Self.sampleRate,
        channels: AVAudioChannelCount(Self.channels)
      )
    else { return false }
    let renderer = PlayoutRenderer(getPlayoutData: delegate.getPlayoutData, eq: eq)
    let node = AVAudioSourceNode(format: format) { _, timestamp, frameCount, output in
      renderer.render(timestamp: timestamp, frames: frameCount, output: output)
    }
    let engine = AVAudioEngine()
    engine.attach(node)
    // Solo la salida: nunca se toca `inputNode`, que abriría el micrófono.
    engine.connect(node, to: engine.mainMixerNode, format: format)
    node.volume = volume
    engine.prepare()
    let observer = NotificationCenter.default.addObserver(
      forName: .AVAudioEngineConfigurationChange,
      object: engine,
      queue: nil
    ) { [weak self] _ in self?.configurationChanged() }
    locked {
      self.engine = engine
      self.node = node
      self.renderer = renderer
      self.observer = observer
    }
    return true
  }

  func startPlayout() -> Bool {
    guard let engine = locked({ engine }) else { return false }
    do {
      try engine.start()
    } catch {
      return false
    }
    locked { playing = true }
    return true
  }

  func stopPlayout() -> Bool {
    let engine = locked { () -> AVAudioEngine? in
      playing = false
      return self.engine
    }
    engine?.stop()
    return true
  }

  func initializeRecording() -> Bool { false }
  func startRecording() -> Bool { false }
  func stopRecording() -> Bool { true }

  /// Cambio de ruta o de formato: el motor se detuvo solo. Se avisa a WebRTC
  /// de que la reproducción seguirá en otro hilo y se vuelve a arrancar.
  private func configurationChanged() {
    guard let delegate = locked({ delegate }) else { return }
    delegate.dispatchAsync { [weak self] in
      guard let self else { return }
      delegate.notifyAudioOutputInterrupted()
      let (engine, playing) = self.locked { (self.engine, self.playing) }
      guard let engine, playing, !engine.isRunning else { return }
      engine.prepare()
      try? engine.start()
    }
  }

  private func teardown() {
    let (engine, node, observer) = locked {
      () -> (AVAudioEngine?, AVAudioSourceNode?, NSObjectProtocol?) in
      let parts = (self.engine, self.node, self.observer)
      self.engine = nil
      self.node = nil
      self.renderer = nil
      self.observer = nil
      return parts
    }
    if let observer { NotificationCenter.default.removeObserver(observer) }
    engine?.stop()
    if let engine, let node { engine.detach(node) }
  }

  private func locked<T>(_ body: () -> T) -> T {
    lock.lock()
    defer { lock.unlock() }
    return body()
  }
}

/// Pide los tramos a WebRTC en el hilo de audio, los separa en los dos
/// canales Float del nodo y los pasa por `eq`. El búfer de trabajo se reserva
/// una sola vez.
private final class PlayoutRenderer {
  private static let maxFrames = 4096
  private let getPlayoutData: RTCAudioDeviceGetPlayoutDataBlock
  private let eq: ShareAudioEq
  private let scratch: UnsafeMutablePointer<Int16>

  init(getPlayoutData: @escaping RTCAudioDeviceGetPlayoutDataBlock, eq: ShareAudioEq) {
    self.getPlayoutData = getPlayoutData
    self.eq = eq
    scratch = .allocate(capacity: Self.maxFrames * 2)
    scratch.initialize(repeating: 0, count: Self.maxFrames * 2)
  }

  deinit {
    scratch.deallocate()
  }

  func render(
    timestamp: UnsafePointer<AudioTimeStamp>,
    frames: AVAudioFrameCount,
    output: UnsafeMutablePointer<AudioBufferList>
  ) -> OSStatus {
    let buffers = UnsafeMutableAudioBufferListPointer(output)
    guard buffers.count >= 2,
      let left = buffers[0].mData?.assumingMemoryBound(to: Float.self),
      let right = buffers[1].mData?.assumingMemoryBound(to: Float.self)
    else { return noErr }
    var done = 0
    let total = Int(frames)
    while done < total {
      let count = min(total - done, Self.maxFrames)
      var flags = AudioUnitRenderActionFlags()
      var list = AudioBufferList(
        mNumberBuffers: 1,
        mBuffers: AudioBuffer(
          mNumberChannels: 2,
          mDataByteSize: UInt32(count * 2 * MemoryLayout<Int16>.size),
          mData: UnsafeMutableRawPointer(scratch)
        )
      )
      let status = getPlayoutData(&flags, timestamp, 0, UInt32(count), &list)
      for i in 0..<count {
        if status == noErr {
          left[done + i] = Float(scratch[2 * i]) / 32768
          right[done + i] = Float(scratch[2 * i + 1]) / 32768
        } else {
          left[done + i] = 0
          right[done + i] = 0
        }
      }
      eq.process(left: left + done, right: right + done, frames: count)
      done += count
    }
    return noErr
  }
}
