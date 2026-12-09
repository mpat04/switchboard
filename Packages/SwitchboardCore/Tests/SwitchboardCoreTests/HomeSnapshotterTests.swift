import Foundation
import Testing
@testable import SwitchboardCore

@MainActor @Test func homeSnapshotCapturesDockWallpaperAppearance() throws {
    let system = FakeSystem()
    system.dock = ["com.b", "com.a"]
    system.names = ["com.b": "Bee", "com.a": "Ay"]
    let image = try makeTempDirectory().appendingPathComponent("wall.png")
    try Data("img".utf8).write(to: image)
    system.wallpaperURL = image
    system.currentAppearance = .dark
    let wallpapers = WallpaperLibrary(directory: try makeTempDirectory())

    let home = HomeSnapshotter.makeHome(dock: system, workspace: system, wallpapers: wallpapers,
                                        wallpaper: system, appearance: system)

    #expect(home.isHome)
    #expect(home.name == "Home")
    #expect(home.apps == [ModeApp(bundleID: "com.b", name: "Bee", openOnSwitch: false),
                          ModeApp(bundleID: "com.a", name: "Ay", openOnSwitch: false)])
    #expect(home.appearance == .dark)
    let copy = try #require(home.wallpaperURL)
    #expect(wallpapers.contains(copy))
    #expect(try Data(contentsOf: copy) == Data("img".utf8))
}

@MainActor @Test func homeSnapshotWithDeletedWallpaperHasNoWallpaper() throws {
    let system = FakeSystem()
    system.wallpaperURL = URL(fileURLWithPath: "/nonexistent/\(UUID().uuidString).jpg")
    let home = HomeSnapshotter.makeHome(dock: system, workspace: system,
                                        wallpapers: WallpaperLibrary(directory: try makeTempDirectory()),
                                        wallpaper: system, appearance: system)
    #expect(home.wallpaperURL == nil)
}
