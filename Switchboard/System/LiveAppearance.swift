import AppKit
import SwitchboardCore

/// Light/dark via System Events (needs the one-time Automation permission).
final class LiveAppearance: AppearanceControlling {
    func current() -> Appearance {
        CFPreferencesAppSynchronize(kCFPreferencesAnyApplication)
        let style = CFPreferencesCopyAppValue("AppleInterfaceStyle" as CFString, kCFPreferencesAnyApplication) as? String
        return style == "Dark" ? .dark : .light
    }

    func set(_ appearance: Appearance) async throws {
        let dark = appearance == .dark ? "true" : "false"
        let source = "tell application \"System Events\" to tell appearance preferences to set dark mode to \(dark)"
        if let message = await AppleScriptRunner.run(source) {
            throw SystemError.appleScript(message)
        }
    }
}
