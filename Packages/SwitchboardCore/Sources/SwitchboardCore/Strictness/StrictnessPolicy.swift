import Foundation

public enum GuardEvent: Sendable { case launched, activated }
public enum GuardAction: Equatable, Sendable { case none, showBanner, quit }

/// Decides what the strictness guard does when an app launches or comes to the front.
public enum StrictnessPolicy {
    /// Minimum gap between two quits of the same app, so a relaunch loop can't spin.
    public static let requitInterval: TimeInterval = 10

    /// While a switch runs (`switching`), nothing happens: the active mode is about to change.
    public static func action(for event: GuardEvent, app: RunningApp, mode: Mode, exempt: Set<String>,
                              allowedThisSession: Set<String>, lastQuitAt: Date?, switching: Bool,
                              now: Date) -> GuardAction {
        guard !switching,
              !mode.isHome,
              let bundleID = app.bundleID,
              app.isRegular,
              !exempt.contains(bundleID),
              !mode.apps.contains(where: { $0.bundleID == bundleID }),
              !allowedThisSession.contains(bundleID)
        else { return .none }

        switch mode.strictness {
        case .justHide, .quit:
            return .none
        case .gentleGuard:
            return event == .activated ? .showBanner : .none
        case .strictBlock:
            if let lastQuitAt, now.timeIntervalSince(lastQuitAt) < requitInterval { return .none }
            return .quit
        }
    }
}
