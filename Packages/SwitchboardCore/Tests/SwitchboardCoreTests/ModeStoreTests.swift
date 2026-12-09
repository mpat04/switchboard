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
