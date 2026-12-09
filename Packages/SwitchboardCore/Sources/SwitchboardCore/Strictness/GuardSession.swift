import Foundation

/// The strictness guard's per-mode memory: session allowances and recent quits.
public struct GuardSession: Sendable {
    public private(set) var allowedThisSession: Set<String> = []
    public private(set) var lastQuitAt: [String: Date] = [:]

    public init() {}

    /// A new mode starts clean, except that apps the switch itself just quit count as quit `now`.
    public mutating func modeDidSwitch(quit: [String], now: Date) {
        allowedThisSession.removeAll()
        lastQuitAt = Dictionary(quit.map { ($0, now) }, uniquingKeysWith: { first, _ in first })
    }

    public mutating func allow(_ bundleID: String) {
        allowedThisSession.insert(bundleID)
    }

    /// Decides what to do and remembers a quit.
    public mutating func handle(_ event: GuardEvent, app: RunningApp, mode: Mode, exempt: Set<String>,
                                switching: Bool, now: Date) -> GuardAction {
        let action = StrictnessPolicy.action(
            for: event, app: app, mode: mode, exempt: exempt, allowedThisSession: allowedThisSession,
            lastQuitAt: app.bundleID.flatMap { lastQuitAt[$0] }, switching: switching, now: now)
        if action == .quit, let id = app.bundleID { lastQuitAt[id] = now }
        return action
    }
}
