import SwiftUI
import AVFoundation

/// Builds the server endpoint URLs from user-entered host/port/token.
struct ServerConfig: Equatable {
    var host: String
    var port: String
    var token: String

    private var base: String { "ws://\(host):\(port)" }
    private var query: String {
        guard !token.isEmpty,
              let escaped = token.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed)
        else { return "" }
        return "?token=\(escaped)"
    }
    var videoURL: URL? { URL(string: "\(base)/ws/video\(query)") }
    var inputURL: URL? { URL(string: "\(base)/ws/input\(query)") }
    var metricsURL: URL? { URL(string: "http://\(host):\(port)/metrics\(query)") }
}

/// Orchestrates the video stream (and, in Stage 2, input) for one connection.
@MainActor
final class RemoteSession: ObservableObject, StoppableSession {
    enum State: Equatable {
        case connecting
        case waitingForVideo
        case connected
        case failed(String)
    }

    @Published var state: State = .connecting
    @Published var lastFrameAgeMs: Double = 0
    @Published var lastInputLatencyMs: Double = 0
    @Published var captureFps: Double = 0
    @Published var encodeFps: Double = 0
    @Published var encodeKbitPerSec: Double = 0
    /// Native pixel size of the stream, used to map input into the letterboxed content rect.
    @Published var videoSize: CGSize = CGSize(width: 16, height: 9)

    let config: ServerConfig
    private weak var displayLayer: AVSampleBufferDisplayLayer?
    private var decoder: H264Decoder?
    private var videoClient: VideoClient?
    private var inputClient: InputClient?
    private var metricsTask: Task<Void, Never>?
    private var livenessTask: Task<Void, Never>?
    private var reconnectTask: Task<Void, Never>?
    private var liveness = StreamLiveness(now: 0)
    private var socketOpened = false
    private var stopped = false
    private var reconnecting = false
    private var retryDelay: TimeInterval = 0.5
    /// Every connection attempt gets an identity. Async callbacks from an earlier socket must not
    /// change the state of a later connection (or revive a session that a profile switch stopped).
    private var connectionEpoch = ConnectionEpoch()

    init(config: ServerConfig) {
        self.config = config
    }

    func attach(displayLayer: AVSampleBufferDisplayLayer) {
        self.displayLayer = displayLayer
    }

    func start() {
        stopped = false
        connect()
    }

    private func connect() {
        guard !stopped else { return }
        reconnectTask?.cancel(); reconnectTask = nil
        metricsTask?.cancel(); metricsTask = nil
        livenessTask?.cancel(); livenessTask = nil
        teardownClients()
        reconnecting = false
        guard let url = config.videoURL else {
            state = .failed("Invalid host/port")
            return
        }
        let connectionID = connectionEpoch.begin()
        liveness = StreamLiveness(now: ProcessInfo.processInfo.systemUptime)
        socketOpened = false
        captureFps = 0; encodeFps = 0; encodeKbitPerSec = 0
        lastFrameAgeMs = 0; lastInputLatencyMs = 0
        state = .connecting
        let decoder = H264Decoder(onSample: { [weak self] sample in self?.enqueue(sample, connectionID: connectionID) })
        decoder.onFormat = { [weak self] size in
            Task { @MainActor in self?.updateVideoSize(size, connectionID: connectionID) }
        }
        self.decoder = decoder
        let client = VideoClient(url: url, decoder: decoder)
        client.onOpen = { [weak self] in Task { @MainActor in self?.handleOpen(connectionID: connectionID) } }
        client.onClose = { [weak self] reason in
            Task { @MainActor in self?.handleDrop(reason, connectionID: connectionID) }
        }
        client.onFrameAge = { [weak self] age in
            Task { @MainActor in self?.updateFrameAge(age, connectionID: connectionID) }
        }
        self.videoClient = client
        client.connect()

        if let inputURL = config.inputURL {
            let input = InputClient(url: inputURL)
            input.onLatency = { [weak self] ms in
                Task { @MainActor in self?.updateInputLatency(ms, connectionID: connectionID) }
            }
            self.inputClient = input
            input.connect()
        }
        startMetricsPolling(connectionID: connectionID)
        startLivenessMonitoring(connectionID: connectionID)
    }

    func stop() {
        stopped = true
        connectionEpoch.invalidate()
        reconnecting = false
        metricsTask?.cancel(); metricsTask = nil
        livenessTask?.cancel(); livenessTask = nil
        reconnectTask?.cancel(); reconnectTask = nil
        teardownClients()
    }

    private func teardownClients() {
        videoClient?.close(); videoClient = nil
        inputClient?.close(); inputClient = nil
        decoder = nil
    }

    private func handleOpen(connectionID: UUID) {
        guard connectionEpoch.permits(connectionID), !stopped, !reconnecting else { return }
        socketOpened = true
        if !liveness.hasVideo { state = .waitingForVideo }
    }

    /// iOS can suspend socket callbacks while backgrounded. Replace that attempt on return;
    /// the connection epoch fences queued callbacks and delayed retries from the previous one.
    func resumeAfterForeground() {
        guard !stopped else { return }
        connect()
    }

    private func updateVideoSize(_ size: CGSize, connectionID: UUID) {
        guard connectionEpoch.permits(connectionID), !stopped else { return }
        videoSize = size
    }

    private func updateFrameAge(_ age: Double, connectionID: UUID) {
        guard connectionEpoch.permits(connectionID), !stopped else { return }
        lastFrameAgeMs = age
    }

    private func updateInputLatency(_ milliseconds: Double, connectionID: UUID) {
        guard connectionEpoch.permits(connectionID), !stopped else { return }
        lastInputLatencyMs = milliseconds
    }

    /// On an unexpected drop, tear down and reconnect with capped backoff.
    private func handleDrop(_ reason: String?, connectionID: UUID) {
        guard connectionEpoch.permits(connectionID), !stopped, !reconnecting else { return }
        reconnecting = true
        state = .failed(reason ?? "Disconnected")
        metricsTask?.cancel(); metricsTask = nil
        livenessTask?.cancel(); livenessTask = nil
        teardownClients()
        let delay = retryDelay
        retryDelay = min(retryDelay * 2, 5)
        reconnectTask = Task { @MainActor [weak self] in
            do { try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000)) }
            catch { return }
            guard let self else { return }
            if self.connectionEpoch.permits(connectionID), !self.stopped { self.connect() }
        }
    }

    private func startLivenessMonitoring(connectionID: UUID) {
        livenessTask = Task { @MainActor [weak self] in
            var tick = 0
            while !Task.isCancelled {
                do { try await Task.sleep(nanoseconds: 1_000_000_000) }
                catch { return }
                guard let self, self.connectionEpoch.permits(connectionID), !self.stopped else { return }
                let now = ProcessInfo.processInfo.systemUptime
                if let reason = self.liveness.failure(now: now) {
                    self.handleDrop(reason, connectionID: connectionID)
                    return
                }
                // Pings test transport health without inventing a frame deadline for a static
                // desktop. One outstanding ping at a time has a separate bounded deadline.
                if self.socketOpened, tick % 5 == 0, self.liveness.beginPing(now: now) {
                    self.videoClient?.ping { [weak self] succeeded in
                        Task { @MainActor in
                            guard let self, self.connectionEpoch.permits(connectionID), !self.stopped,
                                  !self.reconnecting else { return }
                            if succeeded { self.liveness.receivedPong() }
                            else { self.handleDrop("Mac connection lost. Retrying…", connectionID: connectionID) }
                        }
                    }
                }
                tick += 1
            }
        }
    }

    private func startMetricsPolling(connectionID: UUID) {
        metricsTask?.cancel()
        guard let url = config.metricsURL else { return }
        metricsTask = Task { [weak self] in
            while !Task.isCancelled {
                let requestStartedAt = ProcessInfo.processInfo.systemUptime
                if let (data, _) = try? await URLSession.shared.data(from: url),
                   let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    await MainActor.run {
                        guard let self else { return }
                        guard self.connectionEpoch.permits(connectionID), !self.stopped else { return }
                        guard !self.reconnecting else { return }
                        // Additive host status distinguishes an unavailable capture from a
                        // perfectly healthy static desktop. Older hosts omit the field.
                        if let captureRunning = obj["captureRunning"] as? Bool {
                            let accepted = self.liveness.captureAvailabilityChanged(running: captureRunning,
                                now: ProcessInfo.processInfo.systemUptime, requestStartedAt: requestStartedAt)
                            if accepted && !captureRunning { self.state = .waitingForVideo }
                        }
                        self.captureFps = (obj["fps"] as? NSNumber)?.doubleValue ?? 0
                        self.encodeFps = (obj["encodeFps"] as? NSNumber)?.doubleValue ?? 0
                        self.encodeKbitPerSec = ((obj["encodeBitrateBitsPerSec"] as? NSNumber)?.doubleValue ?? 0) / 1000
                    }
                }
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }
    }

    // MARK: - Input helpers (called from the input capture view on the main thread)

    func sendPointer(_ type: String, x: Double, y: Double, button: Int = 0, buttons: Int = 0) {
        inputClient?.send(["type": type, "x": x, "y": y, "button": button, "buttons": buttons])
    }

    func sendScroll(x: Double, y: Double, deltaX: Double, deltaY: Double) {
        inputClient?.send(["type": "scroll", "x": x, "y": y, "deltaX": deltaX, "deltaY": deltaY])
    }

    func sendKey(down: Bool, code: String, shift: Bool, control: Bool, option: Bool, command: Bool) {
        inputClient?.send([
            "type": down ? "keyDown" : "keyUp", "code": code,
            "shiftKey": shift, "ctrlKey": control, "altKey": option, "metaKey": command
        ])
    }

    func sendText(_ text: String) {
        inputClient?.send(["type": "text", "text": text])
    }

    /// Called off the main thread by the decoder; hop to main to touch the layer.
    nonisolated private func enqueue(_ sample: CMSampleBuffer, connectionID: UUID) {
        Task { @MainActor in
            guard self.connectionEpoch.permits(connectionID), !self.stopped else { return }
            guard !self.reconnecting else { return }
            self.liveness.receivedVideo(now: ProcessInfo.processInfo.systemUptime)
            self.retryDelay = 0.5
            self.state = .connected
            guard let layer = self.displayLayer else { return }
            let renderer = layer.sampleBufferRenderer
            if renderer.status == .failed { renderer.flush() }
            renderer.enqueue(sample)
        }
    }
}
