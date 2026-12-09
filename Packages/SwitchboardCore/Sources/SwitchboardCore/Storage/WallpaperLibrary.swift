import Foundation

/// Switchboard's own copies of wallpaper images, so modes survive the originals being moved or deleted.
public struct WallpaperLibrary: Sendable {
    public let directory: URL

    public init(directory: URL) {
        self.directory = directory
    }

    public func contains(_ url: URL) -> Bool {
        url.resolvingSymlinksInPath().deletingLastPathComponent().path
            == directory.resolvingSymlinksInPath().path
    }

    /// Copies `source` into the library under a fresh name; a file already in the library is returned as is.
    public func importImage(at source: URL) throws -> URL {
        if contains(source) { return source }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var name = UUID().uuidString
        if !source.pathExtension.isEmpty { name += "." + source.pathExtension }
        let target = directory.appendingPathComponent(name)
        try FileManager.default.copyItem(at: source, to: target)
        return target
    }

    /// Deletes every library file not in `referenced` and whose name appears in none of `texts`
    /// (for example a moved-aside `modes.json`). Files outside the library are never touched.
    public func removeUnreferenced(keeping referenced: Set<URL>, mentionedIn texts: [String] = []) throws {
        let fm = FileManager.default
        guard fm.fileExists(atPath: directory.path) else { return }
        let keep = Set(referenced.map { $0.resolvingSymlinksInPath().path })
        for file in try fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        where !keep.contains(file.resolvingSymlinksInPath().path)
            && !texts.contains(where: { $0.contains(file.lastPathComponent) }) {
            try fm.removeItem(at: file)
        }
    }
}
