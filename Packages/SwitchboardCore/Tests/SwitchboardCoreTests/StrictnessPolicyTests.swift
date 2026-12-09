import Testing
import Foundation
@testable import SwitchboardCore

@Suite struct StrictnessPolicyTests {
    let now = Date(timeIntervalSince1970: 1_000_000)
    let outsider = regularApp(1, "com.example.outsider")

    func mode(_ s: Strictness, home: Bool = false, apps: [String] = []) -> Mode {
        Mode(name: home ? "Home" : "Work", isHome: home,
             apps: apps.map { ModeApp(bundleID: $0, name: $0, openOnSwitch: false) },
             appearance: .light, strictness: s)
    }

    func act(_ event: GuardEvent, app: RunningApp? = nil, mode m: Mode,
             exempt: Set<String> = ["com.apple.finder"], allowed: Set<String> = [],
             lastQuitAt: Date? = nil) -> GuardAction {
        StrictnessPolicy.action(for: event, app: app ?? outsider, mode: m, exempt: exempt,
                                allowedThisSession: allowed, lastQuitAt: lastQuitAt, now: now)
    }

    @Test func homeNeverActs() {
        #expect(act(.activated, mode: mode(.strictBlock, home: true)) == .none)
    }

    @Test func nilBundleIDIsNone() {
        let app = RunningApp(pid: 2, bundleID: nil, name: "x", isRegular: true)
        #expect(act(.activated, app: app, mode: mode(.strictBlock)) == .none)
    }

    @Test func exemptIsNone() {
        #expect(act(.launched, mode: mode(.strictBlock), exempt: ["com.example.outsider"]) == .none)
    }

    @Test func nonRegularIsNone() {
        let app = RunningApp(pid: 3, bundleID: "com.example.agent", name: "a", isRegular: false)
        #expect(act(.launched, app: app, mode: mode(.strictBlock)) == .none)
    }

    @Test func appInModeIsNone() {
        #expect(act(.launched, mode: mode(.strictBlock, apps: ["com.example.outsider"])) == .none)
    }

    @Test func sessionAllowedIsNone() {
        #expect(act(.activated, mode: mode(.gentleGuard), allowed: ["com.example.outsider"]) == .none)
    }

    @Test func justHideAndQuitAreNone() {
        #expect(act(.activated, mode: mode(.justHide)) == .none)
        #expect(act(.launched, mode: mode(.quit)) == .none)
    }

    @Test func gentleGuardBannersOnActivateOnly() {
        #expect(act(.activated, mode: mode(.gentleGuard)) == .showBanner)
        #expect(act(.launched, mode: mode(.gentleGuard)) == .none)
    }

    @Test func strictBlockQuitsOnBothEvents() {
        #expect(act(.launched, mode: mode(.strictBlock)) == .quit)
        #expect(act(.activated, mode: mode(.strictBlock)) == .quit)
    }

    @Test func quitIsThrottledFor10Seconds() {
        let last = now.addingTimeInterval(-9.9)
        #expect(act(.launched, mode: mode(.strictBlock), lastQuitAt: last) == .none)
    }

    @Test func quitAllowedAgainAfter10Seconds() {
        let last = now.addingTimeInterval(-10)
        #expect(act(.launched, mode: mode(.strictBlock), lastQuitAt: last) == .quit)
    }
}
