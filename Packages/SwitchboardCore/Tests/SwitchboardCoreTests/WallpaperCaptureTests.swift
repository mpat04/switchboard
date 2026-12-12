import Foundation
import Testing
@testable import SwitchboardCore

@Test func captureSavesOnScreenWallpaperIntoModeWithoutOne() throws {
    let image = try makeTempDirectory().appendingPathComponent("beach.jpg")
    try Data("img".utf8).write(to: image)
    let library = WallpaperLibrary(directory: try makeTempDirectory())
    let home = Mode(name: "Home", isHome: true, apps: [], wallpaperURL: nil, appearance: .dark, strictness: .justHide)

    let filled = try #require(WallpaperCapture.filling(home, current: image, library: library))

    let copy = try #require(filled.wallpaperURL)
    #expect(library.contains(copy))
    #expect(try Data(contentsOf: copy) == Data("img".utf8))
    #expect(filled.id == home.id)
}

@Test func captureLeavesASavedWallpaperAlone() throws {
    let image = try makeTempDirectory().appendingPathComponent("new.jpg")
    try Data("img".utf8).write(to: image)
    var mode = Mode.newCustom(name: "Dev")
    mode.wallpaperURL = URL(fileURLWithPath: "/saved/old.jpg")

    #expect(WallpaperCapture.filling(mode, current: image, library: WallpaperLibrary(directory: try makeTempDirectory())) == nil)
}

@Test func captureNeedsAWallpaperFileThatExists() throws {
    let library = WallpaperLibrary(directory: try makeTempDirectory())
    let mode = Mode.newCustom(name: "Dev")

    #expect(WallpaperCapture.filling(mode, current: nil, library: library) == nil)
    // macOS can report a wallpaper whose file was deleted (it keeps showing a cached copy).
    let gone = URL(fileURLWithPath: "/nonexistent/\(UUID().uuidString).jpg")
    #expect(WallpaperCapture.filling(mode, current: gone, library: library) == nil)
}
