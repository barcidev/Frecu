import AVFoundation
import WebRTC
import os

/// `RTCAudioDevice` de solo reproducción: pide a WebRTC tramos estéreo en
/// Int16 intercalado a 48 kHz y los reproduce con un `AVAudioSourceNode` en un
/// `AVAudioEngine` propio. No graba ni abre el micrófono, y no cambia la
/// categoría de la sesión ni la activa: sale por la sesión de la voz. En el
/// render, `eq` aplica la curva de la salida real y el limitador, y después
/// `PlayoutRenderer` aplica la ganancia suavizada (en iOS `AVAudioSourceNode.volume`
/// no atenúa la salida).
final class StereoPlayoutDevice: NSObject, RTCAudioDevice {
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
    get { locked { gain } }
    set {
      let value = PlayoutRenderer.clamp(newValue)
      let currentRenderer = locked { () -> PlayoutRenderer? in
        gain = value
        return renderer
      }
      currentRenderer?.setVolume(value)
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
    let initialGain = locked { gain }
    let renderer = PlayoutRenderer(
      getPlayoutData: delegate.getPlayoutData,
      eq: eq,
      initialVolume: initialGain,
      sampleRate: Self.sampleRate
    )
    let node = AVAudioSourceNode(format: format) { _, timestamp, frameCount, output in
      renderer.render(timestamp: timestamp, frames: frameCount, output: output)
    }
    let engine = AVAudioEngine()
    engine.attach(node)
    // Solo la salida: nunca se toca `inputNode`, que abriría el micrófono.
    engine.connect(node, to: engine.mainMixerNode, format: format)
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
      renderer.setVolume(self.gain)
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
/// canales Float del nodo, los pasa por `eq` y aplica la ganancia suavizada
/// después del limitador. El búfer de trabajo y el candado se reservan una
/// sola vez en `init`: `render` no asigna memoria ni espera.
final class PlayoutRenderer {
  private static let maxFrames = 4096
  private static let smoothingSeconds = 0.015
  private static let settleEpsilon: Float = 1e-5

  private let getPlayoutData: RTCAudioDeviceGetPlayoutDataBlock
  private let eq: ShareAudioEq
  private let scratch: UnsafeMutablePointer<Int16>
  private let lock: UnsafeMutablePointer<os_unfair_lock>
  private let smoothingCoef: Float

  // Compartido, bajo `lock`.
  private var pendingVolume: Float

  // Solo en el hilo de render.
  private var targetVolume: Float
  private var currentVolume: Float

  init(
    getPlayoutData: @escaping RTCAudioDeviceGetPlayoutDataBlock,
    eq: ShareAudioEq,
    initialVolume: Float = 1,
    sampleRate: Double = 48_000
  ) {
    self.getPlayoutData = getPlayoutData
    self.eq = eq
    let clamped = Self.clamp(initialVolume)
    pendingVolume = clamped
    targetVolume = clamped
    currentVolume = clamped
    smoothingCoef = sampleRate > 0 ? Float(1 - exp(-1 / (Self.smoothingSeconds * sampleRate))) : 1
    lock = .allocate(capacity: 1)
    lock.initialize(to: os_unfair_lock())
    scratch = .allocate(capacity: Self.maxFrames * 2)
    scratch.initialize(repeating: 0, count: Self.maxFrames * 2)
  }

  deinit {
    scratch.deallocate()
    lock.deinitialize(count: 1)
    lock.deallocate()
  }

  static func clamp(_ value: Float) -> Float {
    value.isNaN ? 0 : min(max(value, 0), 1)
  }

  func setVolume(_ value: Float) {
    let clamped = Self.clamp(value)
    os_unfair_lock_lock(lock)
    pendingVolume = clamped
    os_unfair_lock_unlock(lock)
  }

  func render(
    timestamp: UnsafePointer<AudioTimeStamp>,
    frames: AVAudioFrameCount,
    output: UnsafeMutablePointer<AudioBufferList>
  ) -> OSStatus {
    syncVolume()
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
      applyGain(left: left + done, right: right + done, frames: count)
      done += count
    }
    return noErr
  }

  /// Toma el volumen pendiente sin bloquear el hilo de audio.
  private func syncVolume() {
    guard os_unfair_lock_trylock(lock) else { return }
    targetVolume = pendingVolume
    os_unfair_lock_unlock(lock)
  }

  /// Escala ambos canales hacia `targetVolume` con transición suave por muestra.
  private func applyGain(
    left: UnsafeMutablePointer<Float>,
    right: UnsafeMutablePointer<Float>,
    frames: Int
  ) {
    if currentVolume == targetVolume {
      if currentVolume == 1 { return }
      if currentVolume == 0 {
        for i in 0..<frames {
          left[i] = 0
          right[i] = 0
        }
        return
      }
      for i in 0..<frames {
        left[i] *= currentVolume
        right[i] *= currentVolume
      }
      return
    }
    for i in 0..<frames {
      currentVolume += (targetVolume - currentVolume) * smoothingCoef
      if abs(targetVolume - currentVolume) < Self.settleEpsilon {
        currentVolume = targetVolume
      }
      left[i] *= currentVolume
      right[i] *= currentVolume
    }
  }
}
