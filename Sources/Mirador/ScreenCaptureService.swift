import Foundation
import CoreGraphics
import CoreMedia
import CoreVideo
import AppKit
#if canImport(CoreImage)
import CoreImage
#endif
#if canImport(ScreenCaptureKit)
import ScreenCaptureKit
#endif
#if canImport(IOKit)
import IOKit.pwr_mgt
#endif

/// Live per-format consumer demand, shared between the HTTP server (which knows how many
/// MJPEG vs video viewers are connected) and the capture callback (which uses it to skip
/// whichever encoder has no consumer). Both encoders are hardware-accelerated but still
/// cost power, so we only run the one a viewer is actually watching.
public final class CaptureConsumers: @unchecked Sendable {
    private let lock = NSLock()
    private var mjpeg = 0
    private var h264 = 0

    public init() {}

    public var wantsMJPEG: Bool { lock.lock(); defer { lock.unlock() }; return mjpeg > 0 }
    public var wantsH264: Bool { lock.lock(); defer { lock.unlock() }; return h264 > 0 }

    public func setMJPEG(_ count: Int) { lock.lock(); mjpeg = max(0, count); lock.unlock() }
    public func setH264(_ count: Int) { lock.lock(); h264 = max(0, count); lock.unlock() }
}

/// Synchronous, thread-safe capture health for HTTP metrics; no actor/socket crossing.
public final class CaptureStatus: @unchecked Sendable {
    private let lock = NSLock()
    private var running = false
    public init() {}
    public var isRunning: Bool { lock.lock(); defer { lock.unlock() }; return running }
    func setRunning(_ value: Bool) { lock.lock(); running = value; lock.unlock() }
}

public actor ScreenCaptureService {
    /// Capture/encode frame rate. The H.264 path targets ~30 fps for near-native feel;
    /// the MJPEG fallback rides the same capture clock.
    static let captureFps = 30

    private let frameQueue: MJPEGFrameQueue
    private let h264Queue: H264FrameQueue
    private let consumers: CaptureConsumers
    private let streamConfiguration: StreamConfiguration
    public nonisolated let status = CaptureStatus()
    private var running = false { didSet { status.setRunning(running) } }
    private var stream: AnyObject?
    private var streamOutput: AnyObject?
    private var h264Encoder: H264Encoder?
    private var frameStats = CaptureFrameStats()
    /// IOPMAssertionID (UInt32) held while capturing to keep the display awake; 0 = none.
    private var displaySleepAssertion: UInt32 = 0
    private var systemSleepAssertion: UInt32 = 0
    private var wakeAssertion: UInt32 = 0
    private var wakeObservers: [NSObjectProtocol] = []
    private var recoveryController: CaptureRecoveryController?

    private func recovery() -> CaptureRecoveryController {
        if let recoveryController { return recoveryController }
        let controller = CaptureRecoveryController(
            begin: { [weak self] in try await self?.startAttempt() },
            end: { [weak self] in await self?.stopAttempt() })
        recoveryController = controller
        return controller
    }

    public init(frameQueue: MJPEGFrameQueue, h264Queue: H264FrameQueue = H264FrameQueue(capacity: 2), consumers: CaptureConsumers = CaptureConsumers(), streamConfiguration: StreamConfiguration = .configured()) {
        self.frameQueue = frameQueue
        self.h264Queue = h264Queue
        self.consumers = consumers
        self.streamConfiguration = streamConfiguration
    }

    /// H.264 average bitrate (bits/s); override with `MIRADOR_H264_BITRATE_KBPS` for tuning.
    /// Default is generous (30 Mbit/s) so text stays readable during motion on LAN/Tailscale —
    /// still well under the MJPEG path's bandwidth, and H.264 collapses to a trickle when idle.
    static func configuredBitrate() -> Int {
        if let raw = ProcessInfo.processInfo.environment["MIRADOR_H264_BITRATE_KBPS"],
           let kbps = Int(raw.trimmingCharacters(in: .whitespaces)), kbps > 0 {
            return kbps * 1000
        }
        return 30_000_000
    }

    /// Max-allowed H.264 quantizer (1–51, lower = sharper). Default 26 keeps text legible
    /// during motion; override with `MIRADOR_H264_MAX_QP`.
    static func configuredMaxFrameQP() -> Int {
        if let raw = ProcessInfo.processInfo.environment["MIRADOR_H264_MAX_QP"],
           let qp = Int(raw.trimmingCharacters(in: .whitespaces)), (1...51).contains(qp) {
            return qp
        }
        return 26
    }

    public var isRunning: Bool { running }
    public var capturedFrameStats: CaptureFrameStats { frameStats }

    public func start() async throws {
        installWakeObservers()
        try await recovery().start()
    }

    private func startAttempt() async throws {
        guard !running else { return }
        try Task.checkCancellation()

        #if canImport(ScreenCaptureKit)
        do {
            guard CGPreflightScreenCaptureAccess() || CGRequestScreenCaptureAccess() else {
                throw ScreenCaptureServiceError.screenRecordingPermissionDenied
            }

            // Wake BEFORE asking WindowServer for displays or starting SCStream.
            beginPreventDisplaySleep()
            let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
            try Task.checkCancellation()
            guard let display = DisplaySelection.selectDisplay(from: content.displays) else {
                if let requestedName = DisplaySelection.configuredDisplayName() {
                    log("No ScreenCaptureKit display matched MIRADOR_DISPLAY_NAME=\(requestedName)")
                }
                throw ScreenCaptureServiceError.noDisplayAvailable
            }

            let configuration = SCStreamConfiguration()
            configuration.capturesAudio = false
            configuration.minimumFrameInterval = CMTime(value: 1, timescale: CMTimeScale(Self.captureFps))
            configuration.queueDepth = 3
            configuration.pixelFormat = kCVPixelFormatType_32BGRA
            configuration.showsCursor = true
            let captureSize = streamConfiguration.captureSize(forDisplayWidth: display.width, height: display.height)
            configuration.width = Int(captureSize.width)
            configuration.height = Int(captureSize.height)
            let outputSize = streamConfiguration.outputSize(forCaptureSize: captureSize)

            // Hardware H.264 encoder feeding the WebCodecs viewer path. Created here so it
            // exists only while capturing (idle = no VideoToolbox session). MJPEG still
            // works if the session can't be created.
            let encoder = H264Encoder(
                configuration: H264Encoder.Configuration(width: Int(outputSize.width), height: Int(outputSize.height), fps: Self.captureFps, bitrate: Self.configuredBitrate(), maxFrameQP: Self.configuredMaxFrameQP()),
                onAccessUnit: { [h264Queue] data, isKeyframe, encodeMillis in
                    h264Queue.push(data, isKeyframe: isKeyframe, encodeMillis: encodeMillis)
                }
            )
            if encoder == nil {
                log("VideoToolbox H.264 session unavailable; MJPEG-only this session")
            }

            let filter = SCContentFilter(display: display, excludingWindows: [])
            let output = ScreenCaptureStreamOutput(owner: self, h264Encoder: encoder, consumers: consumers, streamConfiguration: streamConfiguration, captureSize: captureSize)
            let stream = SCStream(filter: filter, configuration: configuration, delegate: output)
            do {
                try stream.addStreamOutput(output, type: .screen, sampleHandlerQueue: ScreenCaptureStreamOutput.sampleQueue)
                try await stream.startCapture()
                try Task.checkCancellation()
            } catch {
                try? await stream.stopCapture()
                encoder?.invalidate()
                throw error
            }

            self.stream = stream
            self.streamOutput = output
            self.h264Encoder = encoder
            self.frameStats = CaptureFrameStats()
            self.running = true
            // Keep the display rendering while a viewer is connected — otherwise the display
            // idle-sleeps and ScreenCaptureKit captures a black frame (the cursor still moves).
            let displayName = DisplaySelection.displayName(for: display.displayID) ?? "unknown"
            log("ScreenCaptureKit capture started for displayID=\(display.displayID) displayName=\(displayName) captureSize=\(configuration.width)x\(configuration.height) outputSize=\(Int(outputSize.width))x\(Int(outputSize.height)) policy=\(streamConfiguration.scalingPolicy.rawValue) displaySize=\(display.width)x\(display.height) at ~\(Self.captureFps) fps (h264=\(encoder != nil))")
        } catch {
            self.running = false
            endPreventDisplaySleep()
            log("ScreenCaptureKit capture attempt failed: \(error)")
            throw error
        }
        #else
        throw ScreenCaptureServiceError.screenCaptureKitUnavailable
        #endif
    }

    public func stop() async {
        removeWakeObservers()
        await recovery().stop()
    }

    private func stopAttempt() async {

        // Detach before awaiting stop; callbacks from this retired stream must not
        // restart capture or race a replacement stream.
        let previousStream = stream
        stream = nil
        streamOutput = nil
        running = false
        h264Encoder?.invalidate()
        h264Encoder = nil
        h264Queue.discardBufferedFrames()
        frameQueue.discardBufferedFrames()
        endPreventDisplaySleep()
        #if canImport(ScreenCaptureKit)
        if let stream = previousStream as? SCStream {
            do {
                try await stream.stopCapture()
            } catch {
                log("ScreenCaptureKit stop failed: \(error)")
            }
        }
        #endif
    }

    /// Holds an IOKit assertion that prevents the display from idle-sleeping while streaming, so
    /// the captured frames stay live. Released in `stop()`; idempotent.
    private func beginPreventDisplaySleep() {
        #if canImport(IOKit)
        // Wake the display if it was already asleep when the viewer connected. The hold
        // assertion below only keeps an awake display awake — it won't wake a sleeping one,
        // so without this a viewer connecting after idle-sleep sees a black screen.
        if wakeAssertion != 0 { IOPMAssertionRelease(wakeAssertion); wakeAssertion = 0 }
        IOPMAssertionDeclareUserActivity("Mirador viewer connected" as CFString, kIOPMUserActiveLocal, &wakeAssertion)
        if systemSleepAssertion == 0 {
            let result = IOPMAssertionCreateWithName(
                kIOPMAssertionTypePreventUserIdleSystemSleep as CFString,
                IOPMAssertionLevel(kIOPMAssertionLevelOn),
                "Mirador has an active viewer" as CFString, &systemSleepAssertion)
            if result != kIOReturnSuccess { systemSleepAssertion = 0 }
        }
        Self.nudgeCursorToWakeDisplay()

        guard displaySleepAssertion == 0 else { return }
        var assertionID: IOPMAssertionID = 0
        let reason = "Mirador is streaming this display" as CFString
        let result = IOPMAssertionCreateWithName(
            kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            reason,
            &assertionID
        )
        if result == kIOReturnSuccess {
            displaySleepAssertion = assertionID
        } else {
            log("IOPMAssertionCreateWithName failed (\(result)); display may sleep while streaming")
        }
        #endif
    }

    /// Posts a 1px cursor jiggle (returning to the original position). Real synthetic HID
    /// activity is the most reliable way to wake a sleeping display across hardware, where the
    /// power-assertion API alone can be unreliable. Requires Accessibility (already granted for
    /// input injection).
    private static func nudgeCursorToWakeDisplay() {
        guard let position = CGEvent(source: nil)?.location else { return }
        let nudged = CGPoint(x: position.x + 1, y: position.y)
        CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: nudged, mouseButton: .left)?.post(tap: .cghidEventTap)
        CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: position, mouseButton: .left)?.post(tap: .cghidEventTap)
    }

    private func endPreventDisplaySleep() {
        #if canImport(IOKit)
        for assertion in [displaySleepAssertion, systemSleepAssertion, wakeAssertion] where assertion != 0 {
            IOPMAssertionRelease(assertion)
        }
        displaySleepAssertion = 0
        systemSleepAssertion = 0
        wakeAssertion = 0
        #endif
    }

    private func installWakeObservers() {
        guard wakeObservers.isEmpty else { return }
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification] {
            wakeObservers.append(center.addObserver(forName: name, object: nil, queue: nil) { [weak self] _ in
                Task { await self?.recoverCapture() }
            })
        }
    }

    private func removeWakeObservers() {
        for observer in wakeObservers { NSWorkspace.shared.notificationCenter.removeObserver(observer) }
        wakeObservers.removeAll()
    }

    private func recoverCapture() async {
        await recovery().recover()
    }

    fileprivate func captureStopped(_ stoppedStream: ObjectIdentifier) async {
        guard let stream, ObjectIdentifier(stream) == stoppedStream else { return }
        await recoverCapture()
    }

    /// Asks the H.264 encoder to emit an IDR on its next frame (e.g. when a new viewer
    /// connects while capture is already running). No-op when not capturing.
    public func requestKeyframe() {
        h264Encoder?.requestKeyframe()
    }

    public func recordSyntheticJPEGFrame(bytes: [UInt8]) async {
        frameQueue.push(Data(bytes))
        frameStats = frameStats.recorded(byteCount: bytes.count)
    }

    fileprivate func receiveCapturedJPEG(_ jpeg: Data?, from sourceStream: ObjectIdentifier) async {
        guard running, let stream, ObjectIdentifier(stream) == sourceStream else { return }
        guard let jpeg else {
            frameStats = frameStats.dropped()
            frameQueue.recordIncompleteFrame()
            return
        }
        frameQueue.push(jpeg)
        frameStats = frameStats.recorded(byteCount: jpeg.count)
    }

    private func log(_ message: String) {
        FileHandle.standardError.write(Data("mirador: \(message)\n".utf8))
    }
}

public enum ScreenCaptureServiceError: Error, CustomStringConvertible, Equatable {
    case noDisplayAvailable
    case screenRecordingPermissionDenied
    case screenCaptureKitUnavailable

    public var description: String {
        switch self {
        case .noDisplayAvailable:
            return "No capturable display is available"
        case .screenRecordingPermissionDenied:
            return "Screen Recording permission is not granted"
        case .screenCaptureKitUnavailable:
            return "ScreenCaptureKit is unavailable on this platform"
        }
    }
}

public struct CaptureFrameStats: Equatable, Sendable {
    public let capturedFrames: UInt64
    public let droppedFrames: UInt64
    public let lastFrameByteCount: Int

    public init(capturedFrames: UInt64 = 0, droppedFrames: UInt64 = 0, lastFrameByteCount: Int = 0) {
        self.capturedFrames = capturedFrames
        self.droppedFrames = droppedFrames
        self.lastFrameByteCount = lastFrameByteCount
    }

    public func recorded(byteCount: Int) -> CaptureFrameStats {
        CaptureFrameStats(capturedFrames: capturedFrames + 1, droppedFrames: droppedFrames, lastFrameByteCount: byteCount)
    }

    public func dropped() -> CaptureFrameStats {
        CaptureFrameStats(capturedFrames: capturedFrames, droppedFrames: droppedFrames + 1, lastFrameByteCount: lastFrameByteCount)
    }
}

enum ScreenCaptureSampleValidator {
    static func isCompleteScreenFrame(_ sampleBuffer: CMSampleBuffer) -> Bool {
        #if canImport(ScreenCaptureKit)
        guard let attachments = CMSampleBufferGetSampleAttachmentsArray(sampleBuffer, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]],
              let statusRawValue = attachments.first?[SCStreamFrameInfo.status] as? Int,
              let status = SCFrameStatus(rawValue: statusRawValue) else {
            return sampleBuffer.isValid
        }
        return status == .complete
        #else
        return sampleBuffer.isValid
        #endif
    }
}

#if canImport(CoreImage)
final class ScreenCaptureJPEGEncoder: @unchecked Sendable {
    static let shared = ScreenCaptureJPEGEncoder()

    private let context = CIContext(options: [.cacheIntermediates: false])
    private let colorSpace = CGColorSpaceCreateDeviceRGB()

    func jpegData(from pixelBuffer: CVPixelBuffer, quality: CGFloat) -> Data? {
        let image = CIImage(cvPixelBuffer: pixelBuffer)
        return context.jpegRepresentation(
            of: image,
            colorSpace: colorSpace,
            options: [kCGImageDestinationLossyCompressionQuality as CIImageRepresentationOption: quality]
        )
    }

    func render(_ pixelBuffer: CVPixelBuffer, with configuration: StreamConfiguration, captureSize: CGSize) -> CVPixelBuffer? {
        guard configuration.scalingPolicy == .letterbox, let outputSize = configuration.fixedOutputSize else { return pixelBuffer }
        let width = Int(outputSize.width)
        let height = Int(outputSize.height)
        guard width > 0, height > 0 else { return pixelBuffer }

        var rendered: CVPixelBuffer?
        let attrs: [CFString: Any] = [
            kCVPixelBufferCGImageCompatibilityKey: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey: true,
            kCVPixelBufferIOSurfacePropertiesKey: [:]
        ]
        guard CVPixelBufferCreate(kCFAllocatorDefault, width, height, kCVPixelFormatType_32BGRA, attrs as CFDictionary, &rendered) == kCVReturnSuccess,
              let rendered else { return nil }

        let content = configuration.contentRect(forSourceSize: captureSize)
        let source = CIImage(cvPixelBuffer: pixelBuffer)
        let scaleX = content.width / max(1, source.extent.width)
        let scaleY = content.height / max(1, source.extent.height)
        let scaled = source.transformed(by: CGAffineTransform(scaleX: scaleX, y: scaleY))
            .transformed(by: CGAffineTransform(translationX: content.minX, y: content.minY))
        let canvas = CIImage(color: .black).cropped(to: CGRect(origin: .zero, size: outputSize))
        let composed = scaled.composited(over: canvas)
        context.render(composed, to: rendered, bounds: CGRect(origin: .zero, size: outputSize), colorSpace: colorSpace)
        return rendered
    }
}
#else
final class ScreenCaptureJPEGEncoder: @unchecked Sendable {
    static let shared = ScreenCaptureJPEGEncoder()
    func jpegData(from pixelBuffer: CVPixelBuffer, quality: Double) -> Data? { nil }
}
#endif

#if canImport(ScreenCaptureKit)
private final class ScreenCaptureStreamOutput: NSObject, SCStreamOutput, SCStreamDelegate, @unchecked Sendable {
    static let sampleQueue = DispatchQueue(label: "mirador.screen-capture.samples", qos: .userInitiated)

    private let owner: ScreenCaptureService
    private let h264Encoder: H264Encoder?
    private let consumers: CaptureConsumers
    private let streamConfiguration: StreamConfiguration
    private let captureSize: CGSize

    init(owner: ScreenCaptureService, h264Encoder: H264Encoder?, consumers: CaptureConsumers, streamConfiguration: StreamConfiguration, captureSize: CGSize) {
        self.owner = owner
        self.h264Encoder = h264Encoder
        self.consumers = consumers
        self.streamConfiguration = streamConfiguration
        self.captureSize = captureSize
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of outputType: SCStreamOutputType) {
        guard outputType == .screen else { return }

        let pixelBuffer = ScreenCaptureSampleValidator.isCompleteScreenFrame(sampleBuffer)
            ? CMSampleBufferGetImageBuffer(sampleBuffer)
            : nil

        // Only run the encoder a viewer is actually watching (both are HW-accelerated but
        // still cost power). Apply stream geometry once so H.264 and MJPEG expose the same
        // dimensions and letterbox/content rectangle.
        let renderedPixelBuffer = pixelBuffer.flatMap {
            ScreenCaptureJPEGEncoder.shared.render($0, with: streamConfiguration, captureSize: captureSize)
        }
        if let renderedPixelBuffer, consumers.wantsH264 {
            h264Encoder?.encode(renderedPixelBuffer)
        }
        if consumers.wantsMJPEG {
            let jpeg = renderedPixelBuffer.flatMap { ScreenCaptureJPEGEncoder.shared.jpegData(from: $0, quality: 0.62) }
            let sourceStream = ObjectIdentifier(stream)
            Task { [owner] in
                await owner.receiveCapturedJPEG(jpeg, from: sourceStream)
            }
        }
    }

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        FileHandle.standardError.write(Data("mirador: ScreenCaptureKit stream stopped: \(error)\n".utf8))
        let sourceStream = ObjectIdentifier(stream)
        Task { [owner] in await owner.captureStopped(sourceStream) }
    }
}
#endif
