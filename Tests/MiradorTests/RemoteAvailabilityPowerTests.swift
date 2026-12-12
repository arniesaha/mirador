import Foundation
import Testing
@testable import Mirador

private final class AssertionProbe: @unchecked Sendable {
    let lock = NSLock()
    private var acquired = 0
    private var released: [UInt32] = []
    func acquire() -> UInt32 { lock.lock(); defer { lock.unlock() }; acquired += 1; return UInt32(acquired) }
    func release(_ id: UInt32) { lock.lock(); defer { lock.unlock() }; released.append(id) }
    var counts: [Int] { lock.lock(); defer { lock.unlock() }; return [acquired, released.count] }
}

@Test func remoteAvailabilityRequiresExplicitOptIn() {
    #expect(!RemoteAvailabilityPower.configured(environment: [:]))
    #expect(!RemoteAvailabilityPower.configured(environment: [RemoteAvailabilityPower.environmentKey: "true"]))
    #expect(RemoteAvailabilityPower.configured(environment: [RemoteAvailabilityPower.environmentKey: " 1 "]))
}

@Test func remoteAvailabilityHoldsOnlyOnACAndReleasesOnBatteryAndShutdown() {
    let probe = AssertionProbe()
    let power = RemoteAvailabilityPower(enabled: true, acquire: { probe.acquire() }, release: { probe.release($0) })
    power.start(observePowerChanges: false)
    power.update(onACPower: false)
    #expect(probe.counts == [0, 0])
    power.update(onACPower: true)
    power.update(onACPower: true)
    #expect(probe.counts == [1, 0])
    power.update(onACPower: false)
    #expect(probe.counts == [1, 1])
    power.update(onACPower: true)
    power.stop()
    power.stop()
    power.update(onACPower: true) // late OS notification after stop cannot reacquire
    #expect(probe.counts == [2, 2])
}

@Test func disabledRemoteAvailabilityNeverHoldsAssertion() {
    let probe = AssertionProbe()
    let power = RemoteAvailabilityPower(enabled: false, acquire: { probe.acquire() }, release: { probe.release($0) })
    power.start(observePowerChanges: false)
    power.update(onACPower: true)
    power.stop()
    #expect(probe.counts == [0, 0])
}

@Test func captureSessionDiscardPreservesMonotonicFrameSequence() {
    let h264 = H264FrameQueue(capacity: 2)
    h264.push(Data([1]), isKeyframe: true)
    let oldH264 = h264.latestFrame(after: nil)!
    h264.discardBufferedFrames()
    #expect(h264.latestFrame(after: nil) == nil)
    h264.push(Data([2]), isKeyframe: true)
    #expect(h264.latestFrame(after: oldH264.sequence) != nil)
    let jpeg = MJPEGFrameQueue(capacity: 2)
    jpeg.push(Data([1]))
    let oldJPEG = jpeg.latestFrame(after: nil)!
    jpeg.discardBufferedFrames()
    #expect(jpeg.latestFrame(after: nil) == nil)
    #expect(jpeg.pop() == nil)
    jpeg.push(Data([2]))
    #expect(jpeg.latestFrame(after: oldJPEG.sequence) != nil)
}

@Test func captureRunningMetricsDistinguishStaticCaptureFromRecovery() throws {
    let status = CaptureStatus()
    #expect(!status.isRunning)
    status.setRunning(true)
    #expect(status.isRunning)
    let healthy = MetricsSnapshot(rssBytes: 0, activeStreams: 1, fps: 0, droppedFrames: 0, captureRunning: status.isRunning)
    let healthyJSON = try #require(HTTPResponses.metricsJSON(healthy).data(using: .utf8))
    #expect(try JSONDecoder().decode(MetricsSnapshot.self, from: healthyJSON).captureRunning == true)
    status.setRunning(false)
    let recovering = MetricsSnapshot(rssBytes: 0, activeStreams: 1, fps: 0, droppedFrames: 0, captureRunning: status.isRunning)
    let recoveringJSON = try #require(HTTPResponses.metricsJSON(recovering).data(using: .utf8))
    #expect(try JSONDecoder().decode(MetricsSnapshot.self, from: recoveringJSON).captureRunning == false)
}
