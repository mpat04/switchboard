import Foundation
import Testing
@testable import SwitchboardCore

private let finder = "com.apple.finder", me = "io.github.mpat04.Switchboard"

@MainActor private func engine(_ system: FakeSystem) -> SwitchEngine {
    SwitchEngine(dock: system, workspace: system, wallpaper: system, appearance: system,
                 exemptBundleIDs: [finder, me])
}

private func mode(_ ids: [String], open: Set<String> = [], strictness: Strictness = .gentleGuard,
                  wallpaper: URL? = nil, appearance: Appearance = .light) -> Mode {
    Mode(name: "M", apps: ids.map { ModeApp(bundleID: $0, name: $0, openOnSwitch: open.contains($0)) },
         wallpaperURL: wallpaper, appearance: appearance, strictness: strictness)
}

@MainActor @Test func stepsRunInSpecOrder() async throws {
    let system = FakeSystem()
    system.running = [regularApp(7, "com.other")]
    let image = try makeTempDirectory().appendingPathComponent("w.png")
    try Data().write(to: image)

    let report = await engine(system).switchTo(mode(["com.a"], open: ["com.a"], wallpaper: image, appearance: .dark))

    #expect(system.log == [.setDock(["com.a"]), .hide(7), .launch("com.a"), .wallpaper(image), .appearance(.dark)])
    #expect(report == SwitchReport())
}

@MainActor @Test func homeNeverHidesOrQuits() async {
    let system = FakeSystem()
    system.running = [regularApp(7, "com.other")]
    var home = mode(["com.a"], strictness: .strictBlock)
    home.isHome = true
    _ = await engine(system).switchTo(home)
    #expect(!system.log.contains(.hide(7)))
    #expect(!system.log.contains(.quit(7)))
}

@MainActor @Test func hidesAppsOutsideModeByDefault() async {
    let system = FakeSystem()
    system.running = [regularApp(7, "com.other"), regularApp(8, "com.a")]
    _ = await engine(system).switchTo(mode(["com.a"]))
    #expect(system.log.contains(.hide(7)))
    #expect(!system.log.contains(.hide(8)))
}

@MainActor @Test func quitStrictnessQuitsInsteadOfHiding() async {
    for strictness in [Strictness.quit, .strictBlock] {
        let system = FakeSystem()
        system.running = [regularApp(7, "com.other")]
        _ = await engine(system).switchTo(mode([], strictness: strictness))
        #expect(system.log.contains(.quit(7)))
        #expect(!system.log.contains(.hide(7)))
    }
}

@MainActor @Test func neverTouchesExemptOrNonRegularApps() async {
    let system = FakeSystem()
    system.running = [
        regularApp(1, finder), regularApp(2, me),
        RunningApp(pid: 3, bundleID: "com.agent", name: "Agent", isRegular: false),
        RunningApp(pid: 4, bundleID: nil, name: "NoID", isRegular: true),
    ]
    _ = await engine(system).switchTo(mode([], strictness: .quit))
    #expect(system.log == [.setDock([])])
}

@MainActor @Test func launchesOnlyOpenOnSwitchApps() async {
    let system = FakeSystem()
    system.running = [regularApp(9, "com.running")]
    _ = await engine(system).switchTo(mode(["com.x", "com.y", "com.running"], open: ["com.x", "com.running"]))
    let launches = system.log.filter { if case .launch = $0 { true } else { false } }
    #expect(launches == [.launch("com.x")])   // com.running is already open
}

@MainActor @Test func missingWallpaperIsSkippedNotFatal() async {
    let system = FakeSystem()
    let report = await engine(system).switchTo(
        mode([], wallpaper: URL(fileURLWithPath: "/nonexistent/\(UUID().uuidString).png"), appearance: .dark))
    #expect(system.log.contains(.appearance(.dark)))
    #expect(report.failedSteps.count == 1)
    #expect(report.failedSteps.first?.hasPrefix("Wallpaper") == true)
}

@MainActor @Test func missingAppsReported() async {
    let system = FakeSystem()
    system.installed = ["com.a"]
    let report = await engine(system).switchTo(mode(["com.a", "com.gone"], open: ["com.gone"]))
    #expect(report.missingApps == ["com.gone"])
    #expect(!system.log.contains(.launch("com.gone")))
}

@MainActor @Test func appearanceUnchangedIsNotReapplied() async {
    let system = FakeSystem()
    system.currentAppearance = .dark
    _ = await engine(system).switchTo(mode([], appearance: .dark))
    #expect(system.log == [.setDock([])])
}

@MainActor @Test func concurrentSwitchesRunLatestOnly() async {
    let system = FakeSystem()
    system.blockLaunches = true
    let engine = engine(system)

    let a = Task { await engine.switchTo(mode(["com.a"], open: ["com.a"])) }
    while !system.log.contains(.launch("com.a")) { await Task.yield() }
    #expect(engine.isSwitching)
    let b = Task { await engine.switchTo(mode(["com.b"])) }
    while engine.requestCount < 2 { await Task.yield() }
    let c = Task { await engine.switchTo(mode(["com.c"])) }
    while engine.requestCount < 3 { await Task.yield() }
    system.releaseLaunch()

    #expect(await a.value.superseded == false)
    #expect(await b.value.superseded == true)
    #expect(await c.value.superseded == false)
    #expect(system.log.filter { if case .setDock = $0 { true } else { false } }
            == [.setDock(["com.a"]), .setDock(["com.c"])])
    #expect(!engine.isSwitching)
}

@MainActor @Test func reportListsAppsTheSwitchQuit() async {
    let system = FakeSystem()
    system.running = [regularApp(7, "com.other"), regularApp(8, "com.a"), regularApp(9, finder)]
    let report = await engine(system).switchTo(mode(["com.a"], strictness: .strictBlock))
    #expect(report.quitBundleIDs == ["com.other"])

    let hiding = FakeSystem()
    hiding.running = [regularApp(7, "com.other")]
    #expect(await engine(hiding).switchTo(mode(["com.a"])).quitBundleIDs.isEmpty)
}
