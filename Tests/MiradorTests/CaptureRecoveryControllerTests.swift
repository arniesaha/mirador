import Foundation
import Testing
@testable import Mirador

private actor RecoveryProbe {
    var starts = 0
    var stops = 0
    var failures: Int
    let failure: ScreenCaptureServiceError
    var pauses = 0
    private var waiting: CheckedContinuation<Void, Never>?

    init(failures: Int = 0, failure: ScreenCaptureServiceError = .noDisplayAvailable) {
        self.failures = failures
        self.failure = failure
    }
    func begin() throws {
        starts += 1
        if failures > 0 { failures -= 1; throw failure }
    }
    func end() { stops += 1 }
    func pause() async throws {
        pauses += 1
        if let waiting { self.waiting = nil; waiting.resume() }
        try await Task.sleep(for: .seconds(60))
    }
    func waitUntilPaused() async {
        if pauses > 0 { return }
        await withCheckedContinuation { waiting = $0 }
    }
}

@Test func captureRecoveryRetriesTransientDisplayReadinessAndCleansEachFailure() async throws {
    let probe = RecoveryProbe(failures: 2)
    let controller = CaptureRecoveryController(begin: { try await probe.begin() },
        end: { await probe.end() }, pause: { _ in })
    try await controller.start()
    #expect(await probe.starts == 3)
    #expect(await probe.stops == 2)
    await controller.stop()
    #expect(await probe.stops == 3)
}

@Test func captureRecoveryHasBoundedFailureBudgetAndDoesNotRetryPermissionDenial() async {
    for (failure, expected) in [(ScreenCaptureServiceError.noDisplayAvailable, 3),
                               (.screenRecordingPermissionDenied, 1)] {
        let probe = RecoveryProbe(failures: 10, failure: failure)
        let controller = CaptureRecoveryController(attempts: 3, begin: { try await probe.begin() },
            end: { await probe.end() }, pause: { _ in })
        do { try await controller.start(); Issue.record("Expected capture failure") }
        catch { #expect(error as? ScreenCaptureServiceError == failure) }
        #expect(await probe.starts == expected)
        #expect(await probe.stops == expected)
    }
}

@Test func captureRecoveryWakeRestartsOnlyWhileViewerDemandExists() async throws {
    let probe = RecoveryProbe()
    let controller = CaptureRecoveryController(begin: { try await probe.begin() },
        end: { await probe.end() }, pause: { _ in })
    await controller.recover()
    #expect(await probe.starts == 0)
    try await controller.start()
    await controller.recover()
    #expect(await probe.starts == 2)
    #expect(await probe.stops == 1)
    await controller.stop()
    await controller.recover()
    #expect(await probe.starts == 2)
}

@Test func captureRecoveryDisconnectCancelsPendingReadinessBeforeRestart() async throws {
    let probe = RecoveryProbe(failures: 1)
    let controller = CaptureRecoveryController(begin: { try await probe.begin() },
        end: { await probe.end() }, pause: { _ in try await probe.pause() })
    let start = Task { try await controller.start() }
    await probe.waitUntilPaused()
    // The retry is suspended in a cancellable delay, not an actual display/API call.
    await controller.stop()
    _ = try? await start.value
    #expect(await probe.starts == 1)
    try await controller.start()
    #expect(await probe.starts == 2)
    await controller.stop()
}
