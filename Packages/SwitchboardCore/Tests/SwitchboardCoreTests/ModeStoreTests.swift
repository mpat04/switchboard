import Foundation
import Testing
@testable import SwitchboardCore

@Test func roundTripsLibrary() throws {
    let store = ModeStore(directory: try makeTempDirectory())
    let library = sampleLibrary()
    try store.save(library)
    #expect(try store.load() == library)
}

@Test func loadReturnsNilWhenNoFile() throws {
    let store = ModeStore(directory: try makeTempDirectory())
    #expect(try store.load() == nil)
}

@Test func corruptFileIsMovedAsideAndThrows() throws {
    let dir = try makeTempDirectory()
    let file = dir.appendingPathComponent("modes.json")
    try Data("{not json".utf8).write(to: file)
    do {
        _ = try ModeStore(directory: dir).load()
        Issue.record("expected unreadable error")
    } catch let ModeStoreError.unreadable(movedTo) {
        #expect(movedTo.lastPathComponent.hasPrefix("modes.corrupt-"))
        #expect(FileManager.default.fileExists(atPath: movedTo.path))
        #expect(!FileManager.default.fileExists(atPath: file.path))
    }
}

@Test func newerSchemaIsTreatedAsUnreadable() throws {
    let dir = try makeTempDirectory()
    let store = ModeStore(directory: dir)
    var library = sampleLibrary()
    library.schemaVersion = 2
    try store.save(library)
    #expect(throws: ModeStoreError.self) { try store.load() }
    #expect(!FileManager.default.fileExists(atPath: dir.appendingPathComponent("modes.json").path))
}

@Test func libraryWithoutHomeIsUnreadable() throws {
    let store = ModeStore(directory: try makeTempDirectory())
    var library = sampleLibrary()
    library.modes.removeAll { $0.isHome }
    try store.save(library)
    #expect(throws: ModeStoreError.self) { try store.load() }
}

@Test func startupWithoutFileIsFirstLaunch() throws {
    let startup = StoreStartup.load(from: ModeStore(directory: try makeTempDirectory()))
    #expect(startup == .firstLaunch)
    #expect(startup.savesChanges && startup.prunesWallpapers)
}

@Test func startupWithGoodFileLoads() throws {
    let store = ModeStore(directory: try makeTempDirectory())
    let library = sampleLibrary()
    try store.save(library)
    let startup = StoreStartup.load(from: store)
    #expect(startup == .loaded(library))
    #expect(startup.savesChanges && startup.prunesWallpapers)
}

@Test func startupAfterCorruptFileStartsFreshButNeverPrunes() throws {
    let dir = try makeTempDirectory()
    try Data("{not json".utf8).write(to: dir.appendingPathComponent("modes.json"))
    let startup = StoreStartup.load(from: ModeStore(directory: dir))
    guard case .recovered(let movedTo) = startup else { Issue.record("expected .recovered, got \(startup)"); return }
    #expect(movedTo.lastPathComponent.hasPrefix("modes.corrupt-"))
    #expect(startup.savesChanges)
    #expect(!startup.prunesWallpapers)
}

@Test func startupWithUnopenableFileIsReadOnly() throws {
    let dir = try makeTempDirectory()
    // A folder where the file should be: Data(contentsOf:) fails with an I/O error, not .unreadable.
    try FileManager.default.createDirectory(at: dir.appendingPathComponent("modes.json"), withIntermediateDirectories: false)
    let startup = StoreStartup.load(from: ModeStore(directory: dir))
    #expect(startup == .readOnly)
    #expect(!startup.savesChanges)
    #expect(!startup.prunesWallpapers)
}

@Test func startupWhenMoveAsideFailsIsReadOnly() throws {
    let dir = try makeTempDirectory()
    let file = dir.appendingPathComponent("modes.json")
    try Data("{not json".utf8).write(to: file)
    try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: dir.path)
    defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: dir.path) }
    let startup = StoreStartup.load(from: ModeStore(directory: dir))
    #expect(startup == .readOnly)
    #expect(!startup.savesChanges)
    #expect(FileManager.default.fileExists(atPath: file.path))
}
