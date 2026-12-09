import Foundation
@testable import SwitchboardCore

/// A fresh, empty directory under the system temp folder.
func makeTempDirectory() throws -> URL {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("SwitchboardCoreTests-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

func makeHome(apps: [ModeApp] = []) -> Mode {
    Mode(name: "Home", isHome: true, apps: apps, appearance: .dark, strictness: .justHide)
}

func sampleLibrary() -> ModeLibrary {
    let home = makeHome(apps: [ModeApp(bundleID: "com.apple.Safari", name: "Safari", openOnSwitch: false)])
    var work = Mode.newCustom(name: "Work")
    work.apps = [ModeApp(bundleID: "com.apple.dt.Xcode", name: "Xcode", openOnSwitch: true)]
    work.wallpaperURL = URL(fileURLWithPath: "/tmp/wall.jpg")
    work.symbol = "briefcase.fill"
    work.hotkey = Hotkey(carbonKeyCode: 18, carbonModifiers: 4352)
    return ModeLibrary(activeModeID: work.id, modes: [home, work])
}
