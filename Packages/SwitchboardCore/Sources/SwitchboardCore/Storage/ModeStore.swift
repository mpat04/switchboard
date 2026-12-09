import Foundation

public enum ModeStoreError: Error, Equatable {
    /// The file could not be used; it was moved aside so it is never overwritten.
    case unreadable(movedTo: URL)
}

/// Reads and writes `modes.json` in one directory.
public struct ModeStore: Sendable {
    public let directory: URL
    var fileURL: URL { directory.appendingPathComponent("modes.json") }

    public init(directory: URL) {
        self.directory = directory
    }

    /// Returns nil when there is no file yet (first launch).
    public func load() throws -> ModeLibrary? {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return nil }
        let data = try Data(contentsOf: fileURL)
        if let library = try? JSONDecoder().decode(ModeLibrary.self, from: data), library.isValid {
            return library
        }
        throw ModeStoreError.unreadable(movedTo: try moveAside())
    }

    public func save(_ library: ModeLibrary) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try encoder.encode(library).write(to: fileURL, options: .atomic)
    }

    private func moveAside() throws -> URL {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd'T'HHmmss"
        var target = directory.appendingPathComponent("modes.corrupt-\(formatter.string(from: Date())).json")
        var suffix = 1
        while FileManager.default.fileExists(atPath: target.path) {
            suffix += 1
            target = directory.appendingPathComponent("modes.corrupt-\(formatter.string(from: Date()))-\(suffix).json")
        }
        try FileManager.default.moveItem(at: fileURL, to: target)
        return target
    }
}
