import Foundation

/// Builds the Home mode from the Mac's current state (first launch).
public enum HomeSnapshotter {
    /// The wallpaper is copied into `wallpapers` when its file still exists; otherwise Home has none.
    @MainActor
    public static func makeHome(dock: DockControlling, workspace: WorkspaceControlling, wallpapers: WallpaperLibrary,
                                wallpaper: WallpaperControlling, appearance: AppearanceControlling) -> Mode {
        let apps = dock.appBundleIDs().map {
            ModeApp(bundleID: $0, name: workspace.appName(bundleID: $0) ?? $0, openOnSwitch: false)
        }
        let wallpaperCopy = wallpaper.current()
            .filter { FileManager.default.fileExists(atPath: $0.path) }
            .flatMap { try? wallpapers.importImage(at: $0) }
        return Mode(name: "Home", isHome: true, apps: apps, wallpaperURL: wallpaperCopy,
                    appearance: appearance.current(), strictness: .justHide)
    }
}

private extension Optional {
    func filter(_ isIncluded: (Wrapped) -> Bool) -> Wrapped? {
        flatMap { isIncluded($0) ? $0 : nil }
    }
}
