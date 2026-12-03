import AVFoundation
import Flutter
import UIKit
import WebRTC
import XCTest

@testable import Runner

class RunnerTests: XCTestCase {
  func testAC1_renderAppliesGainAfterEqAndSoftLimiter() {
    let eq = ShareAudioEq(sampleRate: 48_000)
    let lowLevel = makeRenderer(eq: eq, initialVolume: 0.4, sample: 8192)
    let (lowLeft, lowRight) = render(lowLevel, frames: 256)
    XCTAssertEqual(lowLeft.last ?? -1, 0.10, accuracy: 1e-4)
    XCTAssertEqual(lowRight.last ?? -1, -0.10, accuracy: 1e-4)

    let muted = makeRenderer(eq: ShareAudioEq(sampleRate: 48_000), initialVolume: 0, sample: 8192)
    let (mutedLeft, mutedRight) = render(muted, frames: 128)
    XCTAssertEqual(mutedLeft.last ?? -1, 0, accuracy: 1e-6)
    XCTAssertEqual(mutedRight.last ?? -1, 0, accuracy: 1e-6)

    // Entrada casi a fondo de escala (~0.976): si el limitador (-1 dBFS ≈ 0.891)
    // corre antes de la ganancia 0.5, la salida queda por debajo de 0.446.
    let hot = makeRenderer(eq: ShareAudioEq(sampleRate: 48_000), initialVolume: 0.5, sample: 32000)
    let (hotLeft, _) = render(hot, frames: 512)
    XCTAssertLessThan(hotLeft.last ?? 1, 0.446)
    XCTAssertGreaterThan(hotLeft.last ?? 0, 0.30)
  }

  func testAC1_volumeChangeGlidesSmoothlyWithoutAbruptStep() {
    let renderer = makeRenderer(
      eq: ShareAudioEq(sampleRate: 48_000),
      initialVolume: 1,
      sample: 8192
    )
    renderer.setVolume(0)
    let (firstBlock, _) = render(renderer, frames: 4096)
    XCTAssertGreaterThan(firstBlock[0], 0.24)
    for i in 1..<firstBlock.count {
      XCTAssertLessThan(abs(firstBlock[i] - firstBlock[i - 1]), 0.005)
      XCTAssertLessThanOrEqual(firstBlock[i], firstBlock[i - 1] + 1e-6)
    }

    let (settledBlock, _) = render(renderer, frames: 4096)
    XCTAssertEqual(settledBlock.last ?? -1, 0, accuracy: 1e-4)
  }

  func testAC2_deviceVolumeClampsAndInitialVolumeClamps() {
    let device = StereoPlayoutDevice()
    device.volume = -0.5
    XCTAssertEqual(device.volume, 0, accuracy: 1e-6)
    device.volume = 1.8
    XCTAssertEqual(device.volume, 1, accuracy: 1e-6)
    device.volume = 0.35
    XCTAssertEqual(device.volume, 0.35, accuracy: 1e-6)

    let clampedHigh = makeRenderer(
      eq: ShareAudioEq(sampleRate: 48_000),
      initialVolume: 2.5,
      sample: 8192
    )
    let (highLeft, _) = render(clampedHigh, frames: 64)
    XCTAssertEqual(highLeft.last ?? -1, 0.25, accuracy: 1e-4)

    let nanRenderer = makeRenderer(
      eq: ShareAudioEq(sampleRate: 48_000),
      initialVolume: .nan,
      sample: 8192
    )
    let (nanLeft, _) = render(nanRenderer, frames: 64)
    XCTAssertEqual(nanLeft.last ?? -1, 0, accuracy: 1e-6)
  }

  func testAC1_configurationAppliesRelayPolicyOnlyWhenRelay() {
    let relayConfig = ShareAudioReceiver.configuration([
      "iceTransportPolicy": "relay",
      "iceServers": [
        [
          "urls": "turn:turn.example.com:3478",
          "username": "u",
          "credential": "p",
        ],
      ],
    ])
    XCTAssertEqual(relayConfig.sdpSemantics, .unifiedPlan)
    XCTAssertEqual(relayConfig.iceTransportPolicy, .relay)
    XCTAssertEqual(relayConfig.iceServers.count, 1)

    let defaultConfig = ShareAudioReceiver.configuration([
      "iceServers": [
        ["urls": ["stun:stun.example.com:3478"]],
      ],
    ])
    XCTAssertEqual(defaultConfig.sdpSemantics, .unifiedPlan)
    XCTAssertEqual(defaultConfig.iceTransportPolicy, .all)
    XCTAssertEqual(defaultConfig.iceServers.count, 1)

    let otherPolicyConfig = ShareAudioReceiver.configuration([
      "iceTransportPolicy": "all",
    ])
    XCTAssertEqual(otherPolicyConfig.iceTransportPolicy, .all)
    XCTAssertTrue(otherPolicyConfig.iceServers.isEmpty)
  }

  func testAC4_onceFlutterResultCancelsOnceWhenSuperseded() {
    var received: [Any?] = []
    let pending = OnceFlutterResult { received.append($0) }

    pending.cancel()
    pending.complete("v=0")
    pending.cancel()

    XCTAssertEqual(received.count, 1)
    let error = (received.first ?? nil) as? FlutterError
    XCTAssertEqual(error?.code, "cancelled")
    XCTAssertEqual(error?.message, "superseded")
  }

  func testAC4_onceFlutterResultCompletesOnceAndIgnoresLaterCancel() {
    var received: [Any?] = []
    let pending = OnceFlutterResult { received.append($0) }

    pending.complete("v=0\r\n")
    pending.cancel()
    pending.complete("other")

    XCTAssertEqual(received.count, 1)
    XCTAssertEqual((received.first ?? nil) as? String, "v=0\r\n")
  }

  func testAC4_onceFlutterResultCancelsOnDeinitWhenUnresolved() {
    var received: [Any?] = []
    do {
      _ = OnceFlutterResult { received.append($0) }
    }

    XCTAssertEqual(received.count, 1)
    let error = (received.first ?? nil) as? FlutterError
    XCTAssertEqual(error?.code, "cancelled")
    XCTAssertEqual(error?.message, "superseded")
  }

  private func makeRenderer(
    eq: ShareAudioEq,
    initialVolume: Float,
    sample: Int16
  ) -> PlayoutRenderer {
    PlayoutRenderer(
      getPlayoutData: { _, _, _, frames, list in
        let buffers = UnsafeMutableAudioBufferListPointer(list)
        let pcm = buffers[0].mData!.assumingMemoryBound(to: Int16.self)
        for i in 0..<Int(frames) {
          pcm[2 * i] = sample
          pcm[2 * i + 1] = -sample
        }
        return noErr
      },
      eq: eq,
      initialVolume: initialVolume,
      sampleRate: 48_000
    )
  }

  private func render(_ renderer: PlayoutRenderer, frames: Int) -> ([Float], [Float]) {
    var left = [Float](repeating: 0, count: frames)
    var right = [Float](repeating: 0, count: frames)
    var timestamp = AudioTimeStamp()
    let abl = AudioBufferList.allocate(maximumBuffers: 2)
    defer { free(abl.unsafeMutablePointer) }
    left.withUnsafeMutableBufferPointer { lBuf in
      right.withUnsafeMutableBufferPointer { rBuf in
        abl[0] = AudioBuffer(
          mNumberChannels: 1,
          mDataByteSize: UInt32(frames * MemoryLayout<Float>.size),
          mData: lBuf.baseAddress
        )
        abl[1] = AudioBuffer(
          mNumberChannels: 1,
          mDataByteSize: UInt32(frames * MemoryLayout<Float>.size),
          mData: rBuf.baseAddress
        )
        _ = renderer.render(
          timestamp: &timestamp,
          frames: AVAudioFrameCount(frames),
          output: abl.unsafeMutablePointer
        )
      }
    }
    return (left, right)
  }
}

/// Supresor de viento (épica 20261120, corte C2): la versión Swift con señales
/// sintéticas, como la réplica en Dart.
class WindSuppressorTests: XCTestCase {
  /// AC2: una voz armónica de 150 Hz sin viento no se atenúa.
  func testAC2_harmonicVoiceIsNotAttenuated() {
    for rate in [48_000.0, 16_000.0] {
      var voice = [Float](repeating: 0, count: Int(rate * 3))
      var phase = 0.0
      for i in 0..<voice.count {
        phase += 2 * Double.pi * 150 / rate
        var s = 0.0
        var k = 1
        while Double(k) * 150 < 3500 {
          s += sin(Double(k) * phase) / Double(k)
          k += 1
        }
        voice[i] = Float(s * 1000)
      }
      let suppressor = WindSuppressor(sampleRate: rate)
      run(suppressor, &voice, rate: rate)
      XCTAssertTrue(suppressor.voice)
      XCTAssertEqual(suppressor.gain, 1, accuracy: 1e-6)
      XCTAssertLessThan(suppressor.wind, 0.5)
      XCTAssertEqual(suppressor.windFrames, 0)
    }
  }

  /// AC2: el ruido grave aleatorio baja 15 dB o más en los tramos con viento.
  func testAC2_lowRumbleIsAttenuated() {
    var generator = SplitMix(seed: 7)
    for rate in [48_000.0, 16_000.0] {
      var noise = [Float](repeating: 0, count: Int(rate * 3))
      let a = exp(-2 * Double.pi * 100 / rate)
      var first = 0.0
      var second = 0.0
      for i in 0..<noise.count {
        first = a * first + (1 - a) * generator.nextSigned()
        second = a * second + (1 - a) * first
        noise[i] = Float(second * 300_000)
      }
      let suppressor = WindSuppressor(sampleRate: rate)
      run(suppressor, &noise, rate: rate)
      XCTAssertFalse(suppressor.voice)
      XCTAssertGreaterThan(suppressor.windFrames, suppressor.frames / 2)
      XCTAssertGreaterThanOrEqual(10 * log10(suppressor.inEnergy / suppressor.outEnergy), 15)
    }
  }

  /// AC4 (calibrado con la grabación): el soplido sin tono (ruido de
  /// 500–2000 Hz, casi sin graves) cierra la compuerta en ≥ 75 % de los
  /// tramos y sale al menos 12 dB más bajo.
  func testAC4_blowWithoutPitchIsGated() {
    var generator = SplitMix(seed: 11)
    for rate in [48_000.0, 16_000.0] {
      var h1 = Biquad.highPass(cutoff: 500, sampleRate: rate, q: 0.5411961)
      var h2 = Biquad.highPass(cutoff: 500, sampleRate: rate, q: 1.3065630)
      var l1 = Biquad.lowPass(cutoff: 2000, sampleRate: rate, q: 0.5411961)
      var l2 = Biquad.lowPass(cutoff: 2000, sampleRate: rate, q: 1.3065630)
      var blow = [Float](repeating: 0, count: Int(rate * 3))
      for i in 0..<blow.count {
        blow[i] = Float(l2.next(l1.next(h2.next(h1.next(generator.nextSigned())))) * 10_000)
      }
      let input = blow.reduce(0.0) { $0 + Double($1) * Double($1) }
      let suppressor = WindSuppressor(sampleRate: rate)
      run(suppressor, &blow, rate: rate)
      let output = blow.reduce(0.0) { $0 + Double($1) * Double($1) }
      XCTAssertFalse(suppressor.voice)
      XCTAssertLessThan(suppressor.wind, 0.5)
      XCTAssertGreaterThanOrEqual(suppressor.windFrames * 4, suppressor.frames * 3)
      XCTAssertGreaterThanOrEqual(10 * log10(input / output), 12)
    }
  }

  /// AC4 (calibrado con la grabación): en el soplido sin tono aparecen
  /// ventanas con tono sueltas, pero ningún tramo cuenta como voz.
  func testAC4_blowNeverCountsAsVoice() {
    var generator = SplitMix(seed: 13)
    let rate = 48_000.0
    let frame = Int(rate / 100)
    var samples = [Float](repeating: 0, count: Int(rate * 3))
    var h1 = Biquad.highPass(cutoff: 500, sampleRate: rate, q: 0.5411961)
    var l1 = Biquad.lowPass(cutoff: 2000, sampleRate: rate, q: 0.5411961)
    for i in 0..<samples.count {
      samples[i] = Float(l1.next(h1.next(generator.nextSigned())) * 10_000)
    }
    let suppressor = WindSuppressor(sampleRate: rate)
    var voiced = 0
    samples.withUnsafeMutableBufferPointer { buffer in
      var start = 0
      while start + frame <= buffer.count {
        suppressor.process(buffer.baseAddress! + start, count: frame)
        if suppressor.voice { voiced += 1 }
        start += frame
      }
    }
    XCTAssertEqual(voiced, 0)
  }

  /// El silencio sale como silencio.
  func testSilenceStaysSilent() {
    var silence = [Float](repeating: 0, count: 48_000)
    let suppressor = WindSuppressor(sampleRate: 48_000)
    run(suppressor, &silence, rate: 48_000)
    XCTAssertTrue(silence.allSatisfy { $0 == 0 })
    XCTAssertFalse(suppressor.gain.isNaN)
  }

  private func run(_ suppressor: WindSuppressor, _ samples: inout [Float], rate: Double) {
    let frame = Int(rate / 100)
    samples.withUnsafeMutableBufferPointer { buffer in
      var start = 0
      while start + frame <= buffer.count {
        suppressor.process(buffer.baseAddress! + start, count: frame)
        start += frame
      }
    }
  }
}

/// Permiso de vibrar con el micrófono abierto (épica 20261202, corte C11):
/// se fija una vez por sesión de audio, con un centro de avisos propio.
class HapticsDuringRecordingTests: XCTestCase {
  /// AC2: varias vibraciones en la misma sesión de audio lo fijan una sola vez.
  func testAC2_appliesOncePerAudioSession() {
    var calls = 0
    let permission = HapticsDuringRecording(center: NotificationCenter()) { calls += 1 }
    permission.ensure()
    permission.ensure()
    permission.ensure()
    XCTAssertEqual(calls, 1)
  }

  /// AC2: un cambio de categoría, una interrupción o el reinicio de los
  /// servicios de medios lo vuelven a fijar; otros cambios de ruta no.
  func testAC2_reappliesAfterCategoryChangeInterruptionOrReset() {
    let center = NotificationCenter()
    var calls = 0
    let permission = HapticsDuringRecording(center: center) { calls += 1 }
    permission.ensure()

    postRouteChange(center, reason: .newDeviceAvailable)
    postRouteChange(center, reason: .oldDeviceUnavailable)
    permission.ensure()
    XCTAssertEqual(calls, 1)

    postRouteChange(center, reason: .categoryChange)
    permission.ensure()
    permission.ensure()
    XCTAssertEqual(calls, 2)

    center.post(name: AVAudioSession.interruptionNotification, object: nil)
    permission.ensure()
    permission.ensure()
    XCTAssertEqual(calls, 3)

    center.post(name: AVAudioSession.mediaServicesWereResetNotification, object: nil)
    permission.ensure()
    permission.ensure()
    XCTAssertEqual(calls, 4)
  }

  /// AC2: si fijarlo falla, la vibración siguiente lo reintenta.
  func testAC2_retriesAfterFailure() {
    struct Refused: Error {}
    var calls = 0
    var refuse = true
    let permission = HapticsDuringRecording(center: NotificationCenter()) {
      calls += 1
      if refuse { throw Refused() }
    }
    permission.ensure()
    refuse = false
    permission.ensure()
    permission.ensure()
    XCTAssertEqual(calls, 2)
  }

  private func postRouteChange(
    _ center: NotificationCenter,
    reason: AVAudioSession.RouteChangeReason
  ) {
    center.post(
      name: AVAudioSession.routeChangeNotification,
      object: nil,
      userInfo: [AVAudioSessionRouteChangeReasonKey: reason.rawValue]
    )
  }
}

/// Generador determinista para las pruebas.
private struct SplitMix {
  private var state: UInt64

  init(seed: UInt64) { state = seed }

  /// Número uniforme entre −1 y 1.
  mutating func nextSigned() -> Double {
    state &+= 0x9E37_79B9_7F4A_7C15
    var z = state
    z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
    z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
    z ^= z >> 31
    return Double(z >> 11) / Double(1 << 53) * 2 - 1
  }
}
