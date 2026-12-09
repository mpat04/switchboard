import Foundation
@testable import SwitchboardCore

/// One in-memory stand-in for the Dock, running apps, wallpaper and appearance; records every change in order.
@MainActor final class FakeSystem: DockControlling, WorkspaceControlling, WallpaperControlling, AppearanceControlling {
    enum Call: Equatable {
        case setDock([String]), hide(Int32), quit(Int32), launch(String), wallpaper(URL), appearance(Appearance)
    }

    var log: [Call] = []
    var dock: [String] = []
    var installed: Set<String>? = nil          // nil = every app is installed
    var running: [RunningApp] = []
    var names: [String: String] = [:]
    var wallpaperURL: URL?
    var currentAppearance: Appearance = .light
    var blockLaunches = false
    private var launchGate: CheckedContinuation<Void, Never>?

    // DockControlling
    func appBundleIDs() -> [String] { dock }
    func setApps(_ apps: [ModeApp]) throws -> [String] {
        let ids = apps.map(\.bundleID)
        let missing = ids.filter { id in installed.map { !$0.contains(id) } ?? false }
        dock = ids.filter { !missing.contains($0) }
        log.append(.setDock(dock))
        return missing
    }

    // WorkspaceControlling
    func runningApps() -> [RunningApp] { running }
    func hide(pid: Int32) { log.append(.hide(pid)) }
    func quit(pid: Int32) { log.append(.quit(pid)) }
    func launch(bundleID: String) async throws {
        log.append(.launch(bundleID))
        if blockLaunches { await withCheckedContinuation { launchGate = $0 } }
    }
    func appName(bundleID: String) -> String? { names[bundleID] }
    func releaseLaunch() {
        blockLaunches = false
        launchGate?.resume()
        launchGate = nil
    }

    // WallpaperControlling (mimics the live adapter: a missing file throws)
    func current() -> URL? { wallpaperURL }
    func set(_ url: URL) throws {
        guard FileManager.default.fileExists(atPath: url.path) else { throw CocoaError(.fileNoSuchFile) }
        wallpaperURL = url
        log.append(.wallpaper(url))
    }

    // AppearanceControlling
    func current() -> Appearance { currentAppearance }
    func set(_ appearance: Appearance) async throws {
        currentAppearance = appearance
        log.append(.appearance(appearance))
    }
}

func regularApp(_ pid: Int32, _ bundleID: String) -> RunningApp {
    RunningApp(pid: pid, bundleID: bundleID, name: bundleID, isRegular: true)
}
