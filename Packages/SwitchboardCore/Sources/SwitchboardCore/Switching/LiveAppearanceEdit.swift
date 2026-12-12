import Foundation

/// Editing the active mode's light/dark setting should change the Mac right away, not at the next switch.
public enum LiveAppearanceEdit {
    /// The appearance to apply now, or nil when the edit shouldn't touch the Mac: another mode was
    /// edited, the appearance didn't change, or a switch is running (it applies its own appearance).
    public static func target(old: Mode, new: Mode, activeModeID: UUID, isSwitching: Bool) -> Appearance? {
        guard new.id == activeModeID, !isSwitching, old.appearance != new.appearance else { return nil }
        return new.appearance
    }
}
