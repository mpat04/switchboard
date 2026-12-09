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

@Test func displaySymbolDefaults() {
    #expect(makeHome().displaySymbol == "house.fill")
    #expect(Mode.newCustom(name: "Focus").displaySymbol == "circle.grid.2x2.fill")
    var mode = Mode.newCustom(name: "Focus")
    mode.symbol = "moon.fill"
    #expect(mode.displaySymbol == "moon.fill")
}
