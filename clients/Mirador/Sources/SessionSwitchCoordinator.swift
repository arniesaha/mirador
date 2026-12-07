import Combine

@MainActor
protocol StoppableSession: AnyObject {
    func stop()
}

/// Serializes user-directed session changes. The old session always receives stop before a new one
/// becomes active, which prevents a switch/delete flow from leaving two controllable desktops.
@MainActor
final class SessionSwitchCoordinator<Session: StoppableSession>: ObservableObject {
    @Published private(set) var active: Session?

    func activate(_ session: Session) {
        active?.stop()
        active = session
    }

    func leaveActiveSession() {
        active?.stop()
        active = nil
    }
}
