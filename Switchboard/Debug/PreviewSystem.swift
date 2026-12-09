#if DEBUG
import Foundation
import SwitchboardCore

/// In-memory stand-in for the Mac, used by snapshots so the real system is never read or changed.
@MainActor final class PreviewSystem: DockControlling, WorkspaceControlling, WallpaperControlling, AppearanceControlling {
    var dock = ["com.apple.Safari", "com.apple.mail", "com.apple.Notes"]
    var wallpaperURL: URL?
    var appearance: Appearance = .light

    func appBundleIDs() -> [String] { dock }
    func setApps(_ apps: [ModeApp]) throws -> [String] {
        dock = apps.map(\.bundleID)
        return []
    }

    func runningApps() -> [RunningApp] { [] }
    func hide(pid: Int32) {}
    func quit(pid: Int32) {}
    func launch(bundleID: String) async throws {}
    func appName(bundleID: String) -> String? { bundleID.split(separator: ".").last.map(String.init) }

    func current() -> URL? { wallpaperURL }
    func set(_ url: URL) throws { wallpaperURL = url }
    func current() -> Appearance { appearance }
    func set(_ appearance: Appearance) async throws { self.appearance = appearance }
}

extension AppModel {
    /// A model on sample data: Home (active), Work with ⌃⌥1, and Study. Uses a temp store and no global hotkeys.
    static func preview() -> AppModel {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("SwitchboardPreview-\(UUID().uuidString)", isDirectory: true)
        let store = ModeStore(directory: directory)
        let home = Mode(name: "Home", isHome: true, apps: [
            ModeApp(bundleID: "com.apple.Safari", name: "Safari", openOnSwitch: false),
            ModeApp(bundleID: "com.apple.mail", name: "Mail", openOnSwitch: false),
            ModeApp(bundleID: "com.apple.Notes", name: "Notes", openOnSwitch: false),
            ModeApp(bundleID: "com.apple.Maps", name: "Maps", openOnSwitch: false),
        ], appearance: .light, strictness: .justHide)
        let work = Mode(name: "Work", symbol: "briefcase.fill", apps: [
            ModeApp(bundleID: "com.apple.dt.Xcode", name: "Xcode", openOnSwitch: true),
        ], appearance: .dark, hotkey: Hotkey(carbonKeyCode: 18, carbonModifiers: 6144), strictness: .gentleGuard)
        let study = Mode(name: "Study", symbol: "book.fill", appearance: .light, strictness: .gentleGuard)
        try? store.save(ModeLibrary(activeModeID: home.id, modes: [home, work, study]))
        let system = PreviewSystem()
        return AppModel(store: store, wallpapers: WallpaperLibrary(directory: directory.appendingPathComponent("Wallpapers")),
                        dock: system, workspace: system, wallpaper: system, appearance: system,
                        registersHotkeys: false, startsSystemWatchers: false)
    }
}
#endif
