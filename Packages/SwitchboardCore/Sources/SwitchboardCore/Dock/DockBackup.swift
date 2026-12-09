import Foundation

/// Timestamped copies of the Dock's preferences, written before every Dock change.
/// Restore one with: `defaults import com.apple.dock <file>; killall Dock`.
public struct DockBackup: Sendable {
    public let directory: URL
    public let keep: Int

    public init(directory: URL, keep: Int = 20) {
        self.directory = directory
        self.keep = keep
    }

    /// Writes `data` to a new file (never overwriting), then deletes all but the newest `keep` backups.
    @discardableResult
    public func backUp(_ data: Data, now: Date = Date()) throws -> URL {
        let fm = FileManager.default
        try fm.createDirectory(at: directory, withIntermediateDirectories: true)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyyMMdd'T'HHmmss'Z'"
        let stamp = formatter.string(from: now)
        var target = directory.appendingPathComponent("com.apple.dock-\(stamp).plist")
        var n = 1
        while fm.fileExists(atPath: target.path) {
            n += 1
            target = directory.appendingPathComponent("com.apple.dock-\(stamp)_\(n).plist")
        }
        try data.write(to: target, options: .withoutOverwriting)
        try prune()
        return target
    }

    private func prune() throws {
        let fm = FileManager.default
        // Names sort chronologically: UTC timestamp, then "_n" for same-second duplicates.
        let backups = try fm.contentsOfDirectory(atPath: directory.path)
            .filter { $0.hasPrefix("com.apple.dock-") && $0.hasSuffix(".plist") }
            .sorted { sortKey($0) < sortKey($1) }
        for name in backups.dropLast(keep) {
            try fm.removeItem(at: directory.appendingPathComponent(name))
        }
    }

    private func sortKey(_ name: String) -> String {
        let base = name.dropLast(".plist".count)
        return base.contains("_") ? String(base) : base + "_1"
    }
}
