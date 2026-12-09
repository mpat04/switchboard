import Foundation
import Testing
@testable import SwitchboardCore

@Suite struct AutosaveReconcilerTests {
    let safari = ModeApp(bundleID: "com.apple.Safari", name: "Safari", openOnSwitch: true)
    let mail = ModeApp(bundleID: "com.apple.mail", name: "Mail", openOnSwitch: false)
    let notes = ModeApp(bundleID: "com.apple.Notes", name: "Notes", openOnSwitch: true)

    func mode(apps: [ModeApp]) -> Mode {
        Mode(name: "Work", apps: apps, wallpaperURL: URL(fileURLWithPath: "/w/a.jpg"),
             appearance: .light, strictness: .gentleGuard)
    }

    func snap(_ ids: [String], wall: String = "/w/a.jpg", _ appearance: Appearance = .light) -> SystemSnapshot {
        SystemSnapshot(dockBundleIDs: ids, wallpaperURL: URL(fileURLWithPath: wall), appearance: appearance)
    }

    let name: (String) -> String = { "Name(\($0))" }

    @Test func noChangeReturnsNil() {
        let s = snap(["com.apple.Safari"])
        #expect(AutosaveReconciler.reconcile(mode: mode(apps: [safari]), baseline: s, observed: s, appName: name) == nil)
    }

    @Test func pinAddsAppWithOpenOnSwitchOff() {
        let base = snap(["com.apple.Safari"])
        let obs = snap(["com.apple.Safari", "com.foo.Bar"])
        let result = AutosaveReconciler.reconcile(mode: mode(apps: [safari]), baseline: base, observed: obs, appName: name)
        #expect(result?.apps == [safari, ModeApp(bundleID: "com.foo.Bar", name: "Name(com.foo.Bar)", openOnSwitch: false)])
    }

    @Test func unpinRemovesApp() {
        let base = snap(["com.apple.Safari", "com.apple.mail"])
        let obs = snap(["com.apple.Safari"])
        let result = AutosaveReconciler.reconcile(mode: mode(apps: [safari, mail]), baseline: base, observed: obs, appName: name)
        #expect(result?.apps == [safari])
    }

    @Test func reorderKeepsToggles() {
        let base = snap(["com.apple.Safari", "com.apple.mail"])
        let obs = snap(["com.apple.mail", "com.apple.Safari"])
        let result = AutosaveReconciler.reconcile(mode: mode(apps: [safari, mail]), baseline: base, observed: obs, appName: name)
        #expect(result?.apps == [mail, safari])
    }

    @Test func wallpaperChangeIsSaved() {
        let base = snap(["com.apple.Safari"])
        let obs = snap(["com.apple.Safari"], wall: "/w/b.jpg")
        let result = AutosaveReconciler.reconcile(mode: mode(apps: [safari]), baseline: base, observed: obs, appName: name)
        #expect(result?.wallpaperURL == URL(fileURLWithPath: "/w/b.jpg"))
        #expect(result?.apps == [safari])
    }

    @Test func appearanceChangeIsSaved() {
        let base = snap(["com.apple.Safari"])
        let obs = snap(["com.apple.Safari"], .dark)
        let result = AutosaveReconciler.reconcile(mode: mode(apps: [safari]), baseline: base, observed: obs, appName: name)
        #expect(result?.appearance == .dark)
    }

    @Test func stateMatchingBaselineIsIgnored() {
        // Mode differs from the system, but the system hasn't moved since baseline.
        let s = snap(["com.apple.mail"], wall: "/w/z.jpg", .dark)
        #expect(AutosaveReconciler.reconcile(mode: mode(apps: [safari]), baseline: s, observed: s, appName: name) == nil)
    }

    @Test func onlyChangedFieldsAreWritten() {
        let base = snap(["com.apple.mail"])
        let obs = snap(["com.apple.mail"], .dark)
        let result = AutosaveReconciler.reconcile(mode: mode(apps: [safari, notes]), baseline: base, observed: obs, appName: name)
        #expect(result?.apps == [safari, notes])
        #expect(result?.appearance == .dark)
    }

    @Test func nilWallpaperObservationIsIgnored() {
        let base = snap(["com.apple.Safari"])
        let obs = SystemSnapshot(dockBundleIDs: ["com.apple.Safari"], wallpaperURL: nil, appearance: .light)
        #expect(AutosaveReconciler.reconcile(mode: mode(apps: [safari]), baseline: base, observed: obs, appName: name) == nil)
    }

    @Test func emptyDockObservationIsIgnored() {
        let base = snap(["com.apple.Safari", "com.apple.mail"])
        let obs = snap([], .dark)
        let result = AutosaveReconciler.reconcile(mode: mode(apps: [safari, mail]), baseline: base, observed: obs, appName: name)
        #expect(result?.apps == [safari, mail])
        #expect(result?.appearance == .dark)
    }

    @Test func appsMissingFromBaselineSurviveDockEdit() {
        // Notes is in the mode but not installed, so the Dock (baseline) never showed it.
        let base = snap(["com.apple.Safari", "com.apple.mail"])
        let obs = snap(["com.apple.mail", "com.apple.Safari", "com.foo.Bar"])
        let result = AutosaveReconciler.reconcile(mode: mode(apps: [safari, notes, mail]), baseline: base, observed: obs,
                                                  appName: name)
        let bar = ModeApp(bundleID: "com.foo.Bar", name: "Name(com.foo.Bar)", openOnSwitch: false)
        #expect(result?.apps == [mail, safari, notes, bar])
    }

    @Test func missingAppSurvivesUnpinOfItsNeighbour() {
        let base = snap(["com.apple.Safari", "com.apple.mail"])
        let obs = snap(["com.apple.mail"])
        let result = AutosaveReconciler.reconcile(mode: mode(apps: [notes, safari, mail]), baseline: base, observed: obs,
                                                  appName: name)
        #expect(result?.apps == [notes, mail])
    }
}
