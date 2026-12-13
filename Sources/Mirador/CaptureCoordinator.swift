import Foundation

/// Demand-driven control of the screen-capture/encode pipeline. The HTTP server
/// acquires capture when the first viewer stream opens and releases it when the last
/// one closes, satisfying the design constraint that the host run no ScreenCaptureKit /
/// VideoToolbox pipeline while idle.
public protocol CaptureControlling: Sendable {
    func acquire()
    func release()
    func requestKeyframe()
}

/// Reference-counts active viewer streams and reconciles the capture service to the
/// desired running state. Calls into the service are serialized through this actor; the
/// reconcile loop re-reads the count each iteration so out-of-order acquire/release
/// bursts still converge to "running iff at least one viewer".
public actor CaptureCoordinator: CaptureControlling {
    private let service: ScreenCaptureService
    private var refCount = 0
    private var reconciling = false
    private var demandRevision = 0

    public init(service: ScreenCaptureService) {
        self.service = service
    }

    public nonisolated func acquire() {
        Task { await self.changeRefCount(by: 1) }
    }

    public nonisolated func release() {
        Task { await self.changeRefCount(by: -1) }
    }

    public nonisolated func requestKeyframe() {
        Task { await self.service.requestKeyframe() }
    }

    private func changeRefCount(by delta: Int) async {
        refCount = max(0, refCount + delta)
        demandRevision += 1
        // Interrupt an in-flight display-readiness retry immediately on last disconnect.
        // The service serializes cancellation/cleanup before any subsequent start.
        if refCount == 0 { await service.stop() }
        await reconcile()
    }

    private func reconcile() async {
        guard !reconciling else { return }
        reconciling = true
        defer { reconciling = false }

        while true {
            let shouldRun = refCount > 0
            let isRunning = await service.isRunning
            if shouldRun == isRunning { break }
            if shouldRun {
                let startingRevision = demandRevision
                do {
                    try await service.start()
                } catch {
                    // A disconnect/reconnect can cancel the awaited start while a new
                    // viewer's reconcile is coalesced into this one. Honor that newer
                    // demand, but do not spin on an unchanged permission/display failure.
                    if demandRevision != startingRevision && refCount > 0 { continue }
                    break
                }
            } else {
                await service.stop()
            }
        }
    }
}
