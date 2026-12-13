import Foundation

/// Serializes demand, cancellation and bounded recovery independently of ScreenCaptureKit.
/// Failed attempts always dispose resources; only a new viewer or wake/error event retries
/// after the budget is exhausted (there is no idle polling or permanent assertion).
actor CaptureRecoveryController {
    typealias Operation = @Sendable () async throws -> Void
    private let begin: Operation
    private let end: @Sendable () async -> Void
    private let pause: @Sendable (Int) async throws -> Void
    private let attempts: Int
    private var demanded = false
    private var revision = 0
    private var worker: Task<Void, Error>?

    init(attempts: Int = 5, begin: @escaping Operation,
         end: @escaping @Sendable () async -> Void,
         pause: @escaping @Sendable (Int) async throws -> Void = { attempt in
             try await Task.sleep(for: .milliseconds(500 * (1 << attempt)))
         }) {
        self.attempts = max(1, attempts)
        self.begin = begin
        self.end = end
        self.pause = pause
    }

    func start() async throws {
        if demanded, let worker { return try await worker.value }
        demanded = true
        try await launch()
    }

    func stop() async {
        demanded = false
        revision += 1
        let current = revision
        let previous = worker
        previous?.cancel()
        let cleanup = Task<Void, Error> { [end] in
            _ = try? await previous?.value
            await end()
        }
        worker = cleanup
        _ = try? await cleanup.value
        if revision == current { worker = nil }
    }

    func recover() async {
        guard demanded else { return }
        worker?.cancel()
        try? await launch(replacing: true)
    }

    private func launch(replacing: Bool = false) async throws {
        revision += 1
        let current = revision
        let previous = worker
        let task = Task { [begin, end, pause, attempts] in
            // Every replacement waits for its predecessor's cancellation/cleanup, so
            // a late stop can never dispose a newly-started capture session.
            _ = try? await previous?.value
            try Task.checkCancellation()
            if replacing { await end() }
            for attempt in 0..<attempts {
                do {
                    try Task.checkCancellation()
                    try await begin()
                    try Task.checkCancellation()
                    return
                } catch {
                    await end()
                    if error is CancellationError || Task.isCancelled { throw CancellationError() }
                    // Permissions and platform errors cannot be repaired by waiting for a display.
                    if let failure = error as? ScreenCaptureServiceError,
                       failure != .noDisplayAvailable { throw error }
                    guard attempt + 1 < attempts else { throw error }
                    try await pause(attempt)
                }
            }
        }
        worker = task
        do {
            try await task.value
            if revision == current { worker = nil }
        } catch {
            if revision == current { worker = nil }
            throw error
        }
    }
}
