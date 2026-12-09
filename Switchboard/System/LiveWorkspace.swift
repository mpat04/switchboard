import AppKit
import SwitchboardCore

final class LiveWorkspace: WorkspaceControlling {
    func runningApps() -> [RunningApp] {
        NSWorkspace.shared.runningApplications.map {
            RunningApp(pid: $0.processIdentifier, bundleID: $0.bundleIdentifier,
                       name: $0.localizedName ?? $0.bundleIdentifier ?? "App",
                       isRegular: $0.activationPolicy == .regular)
        }
    }

    func hide(pid: Int32) {
        NSRunningApplication(processIdentifier: pid)?.hide()
    }

    func quit(pid: Int32) {
        NSRunningApplication(processIdentifier: pid)?.terminate()
    }

    func launch(bundleID: String) async throws {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else {
            throw SystemError.appNotFound(bundleID)
        }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = false
        _ = try await NSWorkspace.shared.openApplication(at: url, configuration: configuration)
    }

    func appName(bundleID: String) -> String? {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return nil }
        return (FileManager.default.displayName(atPath: url.path) as NSString).deletingPathExtension
    }
}
