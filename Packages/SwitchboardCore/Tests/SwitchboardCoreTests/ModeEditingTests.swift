import Foundation
import Testing
@testable import SwitchboardCore

@Test func addAppends() {
    var library = sampleLibrary()
    let mode = Mode.newCustom(name: "Study")
    library.add(mode)
    #expect(library.modes.last == mode)
    #expect(library.modes.count == 3)
}

@Test func updateReplacesByID() {
    var library = sampleLibrary()
    var work = library.modes[1]
    work.name = "Deep work"
    library.update(work)
    #expect(library.modes[1].name == "Deep work")
    library.update(Mode.newCustom(name: "Unknown"))
    #expect(library.modes.count == 2)
}

@Test func updateKeepsHomeFlag() {
    var library = sampleLibrary()
    var home = library.home
    home.isHome = false
    library.update(home)
    #expect(library.modes.filter(\.isHome).count == 1)
    var work = library.modes[1]
    work.isHome = true
    library.update(work)
    #expect(library.modes[1].isHome == false)
    #expect(library.isValid)
}

@Test func removeRefusesHome() {
    var library = sampleLibrary()
    let homeID = library.home.id
    let refusedHome = library.remove(homeID)
    let refusedUnknown = library.remove(UUID())
    #expect(refusedHome == false)
    #expect(refusedUnknown == false)
    #expect(library.modes.count == 2)
}

@Test func removeActiveFallsBackToHome() {
    var library = sampleLibrary()
    let work = library.modes[1]
    library.activeModeID = work.id
    let removed = library.remove(work.id)
    #expect(removed)
    #expect(library.activeModeID == library.home.id)
    #expect(library.modes.count == 1)
}

@Test func referencedWallpapersCollectsNonNil() {
    var library = sampleLibrary()
    #expect(library.referencedWallpapers == [URL(fileURLWithPath: "/tmp/wall.jpg")])
    library.modes[1].wallpaperURL = nil
    #expect(library.referencedWallpapers.isEmpty)
}

@Test func addNeverCreatesSecondHome() {
    var library = sampleLibrary()
    var mode = Mode.newCustom(name: "Sneaky")
    mode.isHome = true
    library.add(mode)
    #expect(library.modes.filter(\.isHome).count == 1)
    #expect(library.modes.last?.isHome == false)
}
