import AppKit
import SwitchboardCore

final class LiveWallpaper: WallpaperControlling {
    func current() -> URL? {
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return nil }
        return NSWorkspace.shared.desktopImageURL(for: screen)
    }

    /// Sets `url` on every connected screen, keeping each screen's scaling options.
    func set(_ url: URL) throws {
        guard FileManager.default.fileExists(atPath: url.path) else { throw SystemError.wallpaperFileMissing(url) }
        for screen in NSScreen.screens {
            let options = NSWorkspace.shared.desktopImageOptions(for: screen) ?? [:]
            try NSWorkspace.shared.setDesktopImageURL(url, for: screen, options: options)
        }
    }
}
