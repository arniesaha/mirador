import Foundation

/// Local monotonic deadlines, independent of host clock skew and capture FPS. A static desktop
/// need not emit frames, so only first-video readiness and transport heartbeat are timed out.
struct StreamLiveness {
    private(set) var startedAt: TimeInterval
    private(set) var hasVideo = false
    private var pingStartedAt: TimeInterval?
    private var captureUnavailableSince: TimeInterval?
    private var videoWaitStartedAt: TimeInterval
    private var lastVideoAt: TimeInterval?

    init(now: TimeInterval) { startedAt = now; videoWaitStartedAt = now }

    mutating func receivedVideo(now: TimeInterval) { hasVideo = true; lastVideoAt = now }

    /// Returns false while an earlier ping is outstanding; late pongs cannot conceal a timeout.
    mutating func beginPing(now: TimeInterval) -> Bool {
        guard pingStartedAt == nil else { return false }
        pingStartedAt = now
        return true
    }

    mutating func receivedPong() { pingStartedAt = nil }

    @discardableResult
    mutating func captureAvailabilityChanged(running: Bool, now: TimeInterval,
                                            requestStartedAt: TimeInterval? = nil) -> Bool {
        // A queued metrics response can describe the old capture even after its replacement
        // has delivered video. Do not discard the only frame of a healthy static desktop.
        if !running, let requestStartedAt, let lastVideoAt, lastVideoAt >= requestStartedAt {
            return false
        }
        if running {
            captureUnavailableSince = nil
        } else if captureUnavailableSince == nil {
            captureUnavailableSince = now
            videoWaitStartedAt = now
            hasVideo = false
        }
        return true
    }

    func failure(now: TimeInterval) -> String? {
        if let pingStartedAt, now - pingStartedAt >= 10 {
            return "Mac is not responding. It may be asleep or offline. Retrying…"
        }
        if let captureUnavailableSince, now - captureUnavailableSince >= 20 {
            return "Mac display is unavailable. Retrying video…"
        }
        if !hasVideo, now - videoWaitStartedAt >= 20 {
            return "No video received. Check the Mac is awake and its display is available. Retrying…"
        }
        return nil
    }
}
