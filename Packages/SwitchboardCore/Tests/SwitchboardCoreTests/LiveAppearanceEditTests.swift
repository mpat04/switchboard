import Foundation
import Testing
@testable import SwitchboardCore

private func editing(_ mode: Mode, to appearance: Appearance) -> Mode {
    var edited = mode; edited.appearance = appearance; return edited
}

@Test func editingTheActiveModesAppearanceAppliesItNow() {
    let dev = Mode.newCustom(name: "Dev")   // starts light
    #expect(LiveAppearanceEdit.target(old: dev, new: editing(dev, to: .dark),
                                      activeModeID: dev.id, isSwitching: false) == .dark)
}

@Test func editingAnInactiveModeLeavesTheMacAlone() {
    let dev = Mode.newCustom(name: "Dev")
    #expect(LiveAppearanceEdit.target(old: dev, new: editing(dev, to: .dark),
                                      activeModeID: UUID(), isSwitching: false) == nil)
}

@Test func otherEditsToTheActiveModeDontTouchAppearance() {
    let dev = Mode.newCustom(name: "Dev")
    var renamed = dev; renamed.name = "Code"
    #expect(LiveAppearanceEdit.target(old: dev, new: renamed, activeModeID: dev.id, isSwitching: false) == nil)
}

@Test func editsDuringASwitchWaitForTheSwitch() {
    let dev = Mode.newCustom(name: "Dev")
    #expect(LiveAppearanceEdit.target(old: dev, new: editing(dev, to: .dark),
                                      activeModeID: dev.id, isSwitching: true) == nil)
}
