import Foundation

/// Saves the wallpaper on screen into a mode that has none, so leaving that mode and coming back restores it.
/// Covers Home when its first-launch snapshot found nothing to copy.
public enum WallpaperCapture {
    /// The mode with a library copy of `current` as its wallpaper; nil when the mode already has one,
    /// or `current` is missing or names a file that no longer exists.
    public static func filling(_ mode: Mode, current: URL?, library: WallpaperLibrary) -> Mode? {
        guard mode.wallpaperURL == nil, let current, FileManager.default.fileExists(atPath: current.path),
              let copy = try? library.importImage(at: current) else { return nil }
        var filled = mode
        filled.wallpaperURL = copy
        return filled
    }
}
