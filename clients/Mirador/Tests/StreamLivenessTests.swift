import XCTest

final class StreamLivenessTests: XCTestCase {
    func testOpenSocketWithoutFirstVideoTimesOut() {
        let health = StreamLiveness(now: 100)
        XCTAssertNil(health.failure(now: 119))
        XCTAssertNotNil(health.failure(now: 120))
    }

    func testStaticDesktopDoesNotRequireRepeatedFrames() {
        var health = StreamLiveness(now: 100)
        health.receivedVideo(now: 100)
        XCTAssertNil(health.failure(now: 100_000))
    }

    func testMissingPongTimesOutEvenAfterVideo() {
        var health = StreamLiveness(now: 100)
        health.receivedVideo(now: 100)
        XCTAssertTrue(health.beginPing(now: 101))
        XCTAssertFalse(health.beginPing(now: 106))
        XCTAssertNil(health.failure(now: 110))
        XCTAssertNotNil(health.failure(now: 111))
    }

    func testPongClearsDeadlineAndAllowsNextPing() {
        var health = StreamLiveness(now: 100)
        health.receivedVideo(now: 100)
        XCTAssertTrue(health.beginPing(now: 101))
        health.receivedPong()
        XCTAssertNil(health.failure(now: 120))
        XCTAssertTrue(health.beginPing(now: 121))
        XCTAssertNotNil(health.failure(now: 131))
    }

    func testNewAttemptMustReceiveItsOwnVideo() {
        var health = StreamLiveness(now: 100)
        health.receivedVideo(now: 100)
        health = StreamLiveness(now: 300)
        XCTAssertFalse(health.hasVideo)
        XCTAssertNotNil(health.failure(now: 320))
    }

    func testLostCaptureAfterVideoHasItsOwnDeadlineDespiteHealthyTransport() {
        var health = StreamLiveness(now: 0)
        health.receivedVideo(now: 0)
        health.captureAvailabilityChanged(running: false, now: 100)
        XCTAssertFalse(health.hasVideo)
        XCTAssertNil(health.failure(now: 119))
        // Repeated metrics must not extend the recovery budget.
        health.captureAvailabilityChanged(running: false, now: 119)
        XCTAssertNotNil(health.failure(now: 120))
    }

    func testRestoredCaptureNeedsFreshVideoAndDoesNotTimeoutHealthyStaticDisplay() {
        var health = StreamLiveness(now: 0)
        health.receivedVideo(now: 0)
        health.captureAvailabilityChanged(running: false, now: 100)
        health.captureAvailabilityChanged(running: true, now: 105)
        XCTAssertFalse(health.hasVideo)
        XCTAssertNil(health.failure(now: 119))
        health.receivedVideo(now: 106)
        XCTAssertNil(health.failure(now: 10_000))
    }

    func testDelayedUnavailableMetricsCannotDiscardNewStaticVideo() {
        var health = StreamLiveness(now: 0)
        health.receivedVideo(now: 105)
        XCTAssertFalse(health.captureAvailabilityChanged(running: false, now: 110, requestStartedAt: 100))
        XCTAssertTrue(health.hasVideo)
        XCTAssertNil(health.failure(now: 1_000))
        // A subsequent request made after that frame can still report a real capture failure.
        XCTAssertTrue(health.captureAvailabilityChanged(running: false, now: 111, requestStartedAt: 110))
        XCTAssertFalse(health.hasVideo)
        XCTAssertNotNil(health.failure(now: 131))
    }
}
