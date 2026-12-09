import Foundation

/// App-side bookkeeping for overlapping switch requests.
public struct SwitchTracker: Equatable, Sendable {
    public struct Ticket: Equatable, Sendable {
        let number: Int
        public let modeID: UUID
        /// True for the first request while none was pending: suspend the observer.
        public let suspendsObserver: Bool
    }

    public private(set) var pending = 0
    /// The mode the newest pending request switches to.
    public private(set) var target: UUID?
    private var latest = 0

    public init() {}

    public var isPending: Bool { pending > 0 }

    public mutating func begin(_ id: UUID) -> Ticket {
        latest += 1
        pending += 1
        target = id
        return Ticket(number: latest, modeID: id, suspendsObserver: pending == 1)
    }

    /// Returns true when no request is left pending: resume the observer.
    /// `target` is cleared only by the newest request, so an older one finishing never hides a newer one.
    public mutating func end(_ ticket: Ticket) -> Bool {
        pending = max(0, pending - 1)
        if ticket.number == latest || pending == 0 { target = nil }
        return pending == 0
    }
}
