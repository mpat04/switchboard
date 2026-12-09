import Foundation
import Testing
@testable import SwitchboardCore

private func files(in dir: URL) throws -> [String] {
    try FileManager.default.contentsOfDirectory(atPath: dir.path).sorted()
}

@Test func backUpWritesDataWithTimestampName() throws {
    let dir = try makeTempDirectory()
    let date = Date(timeIntervalSince1970: 1_800_000_000)
    let url = try DockBackup(directory: dir).backUp(Data("plist".utf8), now: date)
    #expect(url.lastPathComponent.hasPrefix("com.apple.dock-"))
    #expect(url.pathExtension == "plist")
    #expect(try Data(contentsOf: url) == Data("plist".utf8))
}

@Test func backUpNeverOverwrites() throws {
    let dir = try makeTempDirectory()
    let backup = DockBackup(directory: dir)
    let date = Date(timeIntervalSince1970: 1_800_000_000)
    let first = try backup.backUp(Data("one".utf8), now: date)
    let second = try backup.backUp(Data("two".utf8), now: date)
    #expect(first != second)
    #expect(try Data(contentsOf: first) == Data("one".utf8))
    #expect(try files(in: dir).count == 2)
}

@Test func prunesToNewestKept() throws {
    let dir = try makeTempDirectory()
    let backup = DockBackup(directory: dir, keep: 3)
    var written: [URL] = []
    for i in 0..<5 {
        written.append(try backup.backUp(Data("\(i)".utf8), now: Date(timeIntervalSince1970: 1_800_000_000 + Double(i) * 60)))
    }
    #expect(try files(in: dir) == written.suffix(3).map(\.lastPathComponent).sorted())
}

@Test func pruneLeavesOtherFilesAlone() throws {
    let dir = try makeTempDirectory()
    try Data("mine".utf8).write(to: dir.appendingPathComponent("notes.txt"))
    let backup = DockBackup(directory: dir, keep: 1)
    for i in 0..<3 { try backup.backUp(Data(), now: Date(timeIntervalSince1970: 1_800_000_000 + Double(i) * 60)) }
    #expect(try files(in: dir).contains("notes.txt"))
    #expect(try files(in: dir).count == 2)
}
