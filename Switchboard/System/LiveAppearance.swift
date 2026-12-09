import AppKit
import SwitchboardCore

/// Light/dark via System Events (needs the one-time Automation permission).
final class LiveAppearance: AppearanceControlling {
    func current() -> Appearance {
        CFPreferencesAppSynchronize(kCFPreferencesAnyApplication)
        let style = CFPreferencesCopyAppValue("AppleInterfaceStyle" as CFString, kCFPreferencesAnyApplication) as? String
        return style == "Dark" ? .dark : .light
    }

    func set(_ appearance: Appearance) throws {
        let dark = appearance == .dark ? "true" : "false"
        let source = "tell application \"System Events\" to tell appearance preferences to set dark mode to \(dark)"
        var error: NSDictionary?
        NSAppleScript(source: source)?.executeAndReturnError(&error)
        if let error {
            throw SystemError.appleScript(error[NSAppleScript.errorMessage] as? String ?? "unknown error")
        }
    }
}
