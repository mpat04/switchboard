import AppKit
import SwitchboardCore

/// Reads and rewrites `com.apple.dock` `persistent-apps`. Only that key is ever written.
final class LiveDock: DockControlling {
    private let domain = "com.apple.dock" as CFString
    private let backup: DockBackup

    init(backup: DockBackup = DockBackup(directory: AppPaths.dockBackups)) {
        self.backup = backup
    }

    func appBundleIDs() -> [String] {
        DockLayout.appBundleIDs(in: persistentApps())
    }

    func setApps(_ apps: [ModeApp]) throws -> [String] {
        let current = persistentApps()
        let (entries, missing) = DockLayout.persistentApps(for: apps, current: current) {
            NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0)
        }
        // Already in this order: skip the write and the Dock restart (no flicker).
        guard DockLayout.appBundleIDs(in: entries) != DockLayout.appBundleIDs(in: current)
                || entries.count != current.count else { return missing }

        try backup.backUp(try exportDomain())
        CFPreferencesSetAppValue("persistent-apps" as CFString, entries as CFArray, domain)
        guard CFPreferencesAppSynchronize(domain) else { throw SystemError.dockWriteFailed }
        try restartDock()
        return missing
    }

    private func persistentApps() -> [DockEntry] {
        CFPreferencesAppSynchronize(domain)
        return CFPreferencesCopyAppValue("persistent-apps" as CFString, domain) as? [DockEntry] ?? []
    }

    /// The whole domain as a binary plist, the same content `defaults export com.apple.dock` produces.
    /// Throws unless it holds `persistent-apps`, so an empty backup never precedes a write.
    private func exportDomain() throws -> Data {
        CFPreferencesAppSynchronize(domain)
        let keys = CFPreferencesCopyKeyList(domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        let values = keys.map { CFPreferencesCopyMultiple($0, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost) } as? [String: Any] ?? [:]
        guard values["persistent-apps"] != nil else { throw SystemError.dockBackupIncomplete }
        return try PropertyListSerialization.data(fromPropertyList: values, format: .binary, options: 0)
    }

    /// SIGKILL, not SIGTERM: a Dock that quits normally first saves its own `persistent-apps`, which
    /// overwrites the list just written whenever it still had an unsaved change (for example it was
    /// still filling in new tiles from the previous switch). Measured: SIGTERM lost the write 3 of 3
    /// times right after a switch; SIGKILL lost it 0 of 3. launchd relaunches the Dock either way.
    private func restartDock() throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/killall")
        process.arguments = ["-KILL", "Dock"]
        do {
            try process.run()
        } catch {
            throw SystemError.dockRestartFailed(error.localizedDescription)
        }
        process.waitUntilExit()
    }
}
