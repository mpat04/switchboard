import Foundation

/// Where Switchboard keeps its files: ~/Library/Application Support/Switchboard.
enum AppPaths {
    static let root: URL = URL.applicationSupportDirectory.appendingPathComponent("Switchboard", isDirectory: true)
    static let wallpapers = root.appendingPathComponent("Wallpapers", isDirectory: true)
    static let dockBackups = root.appendingPathComponent("DockBackups", isDirectory: true)
}
