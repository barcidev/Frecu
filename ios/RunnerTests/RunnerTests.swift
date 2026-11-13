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
