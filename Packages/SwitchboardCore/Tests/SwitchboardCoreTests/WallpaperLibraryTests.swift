import Foundation
import Testing
@testable import SwitchboardCore

@Test func importCopiesIntoLibrary() throws {
    let source = try makeTempDirectory().appendingPathComponent("beach.JPG")
    try Data("image-bytes".utf8).write(to: source)
    let dir = try makeTempDirectory().appendingPathComponent("Wallpapers")
    let library = WallpaperLibrary(directory: dir)

    let copy = try library.importImage(at: source)

    #expect(copy.deletingLastPathComponent().standardizedFileURL == dir.standardizedFileURL)
    #expect(copy.pathExtension == "JPG")
    #expect(try Data(contentsOf: copy) == Data("image-bytes".utf8))
    #expect(FileManager.default.fileExists(atPath: source.path))
    #expect(library.contains(copy))
    #expect(!library.contains(source))
}

@Test func importOfLibraryFileReturnsSameURL() throws {
    let source = try makeTempDirectory().appendingPathComponent("a.png")
    try Data("x".utf8).write(to: source)
    let library = WallpaperLibrary(directory: try makeTempDirectory())
    let copy = try library.importImage(at: source)
    #expect(try library.importImage(at: copy) == copy)
}

@Test func importOfMissingFileThrows() throws {
    let library = WallpaperLibrary(directory: try makeTempDirectory())
    let missing = URL(fileURLWithPath: "/nonexistent/\(UUID().uuidString).jpg")
    #expect(throws: (any Error).self) { try library.importImage(at: missing) }
}

@Test func removeUnreferencedDeletesOnlyOrphans() throws {
    let src = try makeTempDirectory()
    let library = WallpaperLibrary(directory: try makeTempDirectory())
    let a = src.appendingPathComponent("a.png"), b = src.appendingPathComponent("b.png")
    try Data("a".utf8).write(to: a)
    try Data("b".utf8).write(to: b)
    let keep = try library.importImage(at: a)
    let orphan = try library.importImage(at: b)

    try library.removeUnreferenced(keeping: [keep])

    #expect(FileManager.default.fileExists(atPath: keep.path))
    #expect(!FileManager.default.fileExists(atPath: orphan.path))
    #expect(FileManager.default.fileExists(atPath: b.path))   // originals are never touched
}

@Test func pruneAfterQuarantineKeepsCopiesTheQuarantinedFileReferences() throws {
    let root = try makeTempDirectory()
    let store = ModeStore(directory: root)
    let library = WallpaperLibrary(directory: root.appendingPathComponent("Wallpapers"))
    let src = try makeTempDirectory()
    let a = src.appendingPathComponent("a.png"), b = src.appendingPathComponent("b.png")
    try Data("a".utf8).write(to: a)
    try Data("b".utf8).write(to: b)
    let onlyInQuarantine = try library.importImage(at: a)
    let orphan = try library.importImage(at: b)

    // A modes.json that references the copy but no longer decodes.
    var saved = sampleLibrary()
    saved.modes[1].wallpaperURL = onlyInQuarantine
    try store.save(saved)
    let file = root.appendingPathComponent("modes.json")
    let broken = try String(contentsOf: file, encoding: .utf8).replacingOccurrences(of: "\"schemaVersion\"", with: "\"oops\"")
    try Data(broken.utf8).write(to: file)
    #expect(throws: ModeStoreError.self) { try store.load() }

    try library.removeUnreferenced(keeping: [], mentionedIn: store.quarantinedContents())

    #expect(FileManager.default.fileExists(atPath: onlyInQuarantine.path))
    #expect(!FileManager.default.fileExists(atPath: orphan.path))
}
