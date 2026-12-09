import Foundation
import Testing
@testable import SwitchboardCore

@Test func newCustomDefaultsToGentleGuard() {
    let mode = Mode.newCustom(name: "Focus")
    #expect(mode.name == "Focus")
    #expect(mode.strictness == .gentleGuard)
    #expect(mode.apps.isEmpty)
    #expect(mode.isHome == false)
}

@Test func activeModeFallsBackToHomeForUnknownID() {
    var library = sampleLibrary()
    library.activeModeID = UUID()
    #expect(library.activeMode == library.home)
    #expect(library.home.isHome)
}
