import Foundation

/// A running process as the switch engine and guard see it.
public struct RunningApp: Equatable, Sendable {
    public var pid: Int32
    public var bundleID: String?
    public var name: String
    /// True for ordinary apps with a Dock icon (`NSApplication.ActivationPolicy.regular`).
    public var isRegular: Bool

    public init(pid: Int32, bundleID: String?, name: String, isRegular: Bool) {
        self.pid = pid
        self.bundleID = bundleID
        self.name = name
        self.isRegular = isRegular
    }
}

@MainActor public protocol DockControlling {
    func appBundleIDs() -> [String]
    /// Rewrites the Dock's apps (backing up first). Returns bundle IDs that could not be found.
    func setApps(_ apps: [ModeApp]) throws -> [String]
}

@MainActor public protocol WorkspaceControlling {
    func runningApps() -> [RunningApp]
    func hide(pid: Int32)
    /// Polite quit: the app may show save prompts or refuse.
    func quit(pid: Int32)
    func launch(bundleID: String) async throws
    func appName(bundleID: String) -> String?
}

/// Wallpaper on all screens.
@MainActor public protocol WallpaperControlling {
    func current() -> URL?
    func set(_ url: URL) throws
}

@MainActor public protocol AppearanceControlling {
    func current() -> Appearance
    func set(_ appearance: Appearance) async throws
}

/// The parts of system state that modes own and autosave watches.
public struct SystemSnapshot: Equatable, Sendable {
    public var dockBundleIDs: [String]
    public var wallpaperURL: URL?
    public var appearance: Appearance

    public init(dockBundleIDs: [String], wallpaperURL: URL?, appearance: Appearance) {
        self.dockBundleIDs = dockBundleIDs
        self.wallpaperURL = wallpaperURL
        self.appearance = appearance
    }
}
