import Foundation
import KeyboardShortcuts
import SwitchboardCore

/// Mirrors each mode's `hotkey` (the JSON is the source of truth) into KeyboardShortcuts.
enum HotkeyRegistrar {
    private static var registered: Set<UUID> = []

    static func name(for id: UUID) -> KeyboardShortcuts.Name {
        KeyboardShortcuts.Name("mode-\(id.uuidString)")
    }

    static func sync(_ modes: [Mode], onTrigger: @escaping @MainActor (UUID) -> Void) {
        let present = Set(modes.map(\.id))
        for id in registered.subtracting(present) {
            KeyboardShortcuts.removeHandler(for: name(for: id))
            KeyboardShortcuts.reset([name(for: id)])
        }
        for mode in modes {
            let name = name(for: mode.id)
            KeyboardShortcuts.removeHandler(for: name)
            if let hotkey = mode.hotkey {
                KeyboardShortcuts.setShortcut(
                    .init(carbonKeyCode: hotkey.carbonKeyCode, carbonModifiers: hotkey.carbonModifiers), for: name)
                let id = mode.id
                KeyboardShortcuts.onKeyUp(for: name) { onTrigger(id) }
            } else {
                KeyboardShortcuts.setShortcut(nil, for: name)
            }
        }
        registered = present
    }

    /// For example "⌃⌥1".
    static func display(_ hotkey: Hotkey) -> String {
        KeyboardShortcuts.Shortcut(carbonKeyCode: hotkey.carbonKeyCode, carbonModifiers: hotkey.carbonModifiers).description
    }
}
