import AppKit
import SwitchboardCore

/// Watches launches and activations and applies the active mode's strictness.
@MainActor final class StrictnessGuard {
    private let workspace: WorkspaceControlling
    private let exempt: Set<String>
    private let activeMode: @MainActor () -> Mode
    /// True while any switch is pending: events then are judged by no mode at all (the mode is changing).
    private let isSwitching: @MainActor () -> Bool
    private let banner = GuardBannerPresenter()
    private var observers: [NSObjectProtocol] = []

    private var session = GuardSession()

    init(workspace: WorkspaceControlling, exempt: Set<String>, activeMode: @escaping @MainActor () -> Mode,
         isSwitching: @escaping @MainActor () -> Bool) {
        self.workspace = workspace
        self.exempt = exempt.union(Bundle.main.bundleIdentifier.map { [$0] } ?? [])
        self.activeMode = activeMode
        self.isSwitching = isSwitching
    }

    func start() {
        guard observers.isEmpty else { return }
        let center = NSWorkspace.shared.notificationCenter
        for (name, event) in [(NSWorkspace.didLaunchApplicationNotification, GuardEvent.launched),
                              (NSWorkspace.didActivateApplicationNotification, GuardEvent.activated)] {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
                MainActor.assumeIsolated { if let app { self?.handle(event, app) } }
            })
        }
    }

    /// Called after every mode switch: a new mode starts with a clean slate, except that apps the switch
    /// itself just quit aren't quit a second time within the re-quit interval.
    func modeDidSwitch(quit: [String], now: Date = Date()) {
        session.modeDidSwitch(quit: quit, now: now)
        banner.dismiss()
    }

    private func handle(_ event: GuardEvent, _ running: NSRunningApplication) {
        if running.processIdentifier == ProcessInfo.processInfo.processIdentifier { return }
        let app = RunningApp(pid: running.processIdentifier, bundleID: running.bundleIdentifier,
                             name: running.localizedName ?? running.bundleIdentifier ?? "App",
                             isRegular: running.activationPolicy == .regular)
        let mode = activeMode()
        let action = session.handle(event, app: app, mode: mode, exempt: exempt, switching: isSwitching(),
                                    now: Date())

        switch action {
        case .none:
            break
        case .quit:
            workspace.quit(pid: app.pid)
        case .showBanner:
            guard let id = app.bundleID else { return }
            let pid = app.pid
            banner.show(
                appName: app.name, modeName: mode.name,
                icon: running.icon ?? NSImage(named: NSImage.applicationIconName) ?? NSImage(),
                onHide: { [weak self] in self?.workspace.hide(pid: pid) },
                onAllow: { [weak self] in self?.session.allow(id) })
        }
    }
}
