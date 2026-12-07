import Foundation

/// Single-session generation gate. Every socket callback carries the ID minted for its connection;
/// once stopped or superseded, that ID can no longer update state or schedule a reconnect.
struct ConnectionEpoch {
    private(set) var activeID: UUID?

    mutating func begin() -> UUID {
        let id = UUID()
        activeID = id
        return id
    }

    mutating func invalidate() {
        activeID = nil
    }

    func permits(_ id: UUID) -> Bool {
        activeID == id
    }
}
