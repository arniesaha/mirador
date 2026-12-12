import Foundation
import IOKit.ps
import IOKit.pwr_mgt

/// Opt-in idle-system availability. Never prevents forced sleep or holds the display on.
/// Capture/encode remains entirely demand-driven, including while this assertion is held.
final class RemoteAvailabilityPower: @unchecked Sendable {
    static let environmentKey = "MIRADOR_KEEP_AVAILABLE_ON_AC"
    private let lock = NSLock()
    private let enabled: Bool
    private let acquire: @Sendable () -> UInt32
    private let release: @Sendable (UInt32) -> Void
    private var assertion: UInt32 = 0
    private var notificationSource: CFRunLoopSource?
    private var active = false

    static func configured(environment: [String: String] = ProcessInfo.processInfo.environment) -> Bool {
        environment[environmentKey]?.trimmingCharacters(in: .whitespacesAndNewlines) == "1"
    }

    init(enabled: Bool = RemoteAvailabilityPower.configured(),
         acquire: @escaping @Sendable () -> UInt32 = {
             var identifier: IOPMAssertionID = 0
             let result = IOPMAssertionCreateWithName(
                 kIOPMAssertionTypePreventUserIdleSystemSleep as CFString,
                 IOPMAssertionLevel(kIOPMAssertionLevelOn),
                 "Mirador remote availability on AC power" as CFString, &identifier)
             return result == kIOReturnSuccess ? identifier : 0
         }, release: @escaping @Sendable (UInt32) -> Void = { IOPMAssertionRelease($0) }) {
        self.enabled = enabled
        self.acquire = acquire
        self.release = release
    }

    func start(observePowerChanges: Bool = true) {
        guard enabled else { return }
        lock.lock()
        guard !active else { lock.unlock(); return }
        active = true
        if observePowerChanges {
            let context = Unmanaged.passUnretained(self).toOpaque()
            notificationSource = IOPSNotificationCreateRunLoopSource({ context in
                guard let context else { return }
                Unmanaged<RemoteAvailabilityPower>.fromOpaque(context).takeUnretainedValue().refreshPowerSource()
            }, context)?.takeRetainedValue()
            if let notificationSource {
                CFRunLoopAddSource(CFRunLoopGetMain(), notificationSource, .commonModes)
            }
        }
        lock.unlock()
        if observePowerChanges { refreshPowerSource() }
    }

    private func refreshPowerSource() {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let type = IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue() else {
            update(onACPower: false)
            return
        }
        update(onACPower: type as String == kIOPSACPowerValue)
    }

    /// Separated from OS observation so AC/battery transitions are covered without
    /// changing a test machine's power settings or holding real assertions.
    func update(onACPower: Bool) {
        lock.lock()
        defer { lock.unlock() }
        if enabled && active && onACPower {
            if assertion == 0 { assertion = acquire() }
        } else if assertion != 0 {
            release(assertion)
            assertion = 0
        }
    }

    func stop() {
        lock.lock()
        active = false
        if let notificationSource {
            CFRunLoopSourceInvalidate(notificationSource)
            CFRunLoopRemoveSource(CFRunLoopGetMain(), notificationSource, .commonModes)
            self.notificationSource = nil
        }
        if assertion != 0 { release(assertion); assertion = 0 }
        lock.unlock()
    }

    deinit { stop() }
}
