import AppKit
import SwitchboardCore

/// Watches launches and activations and applies the active mode's strictness.
@MainActor final class StrictnessGuard {
    private let workspace: WorkspaceControlling
    private let exempt: Set<String>
    private let activeMode: @MainActor () -> Mode
    private let banner = GuardBannerPresenter()
    private var observers: [NSObjectProtocol] = []

    private var allowedThisSession: Set<String> = []
    private var lastQuitAt: [String: Date] = [:]

    init(workspace: WorkspaceControlling, exempt: Set<String>, activeMode: @escaping @MainActor () -> Mode) {
        self.workspace = workspace
        self.exempt = exempt.union(Bundle.main.bundleIdentifier.map { [$0] } ?? [])
        self.activeMode = activeMode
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

    /// Called after every mode switch: a new mode starts with a clean slate.
    func modeDidSwitch() {
        allowedThisSession.removeAll()
        lastQuitAt.removeAll()
        banner.dismiss()
    }

    private func handle(_ event: GuardEvent, _ running: NSRunningApplication) {
        if running.processIdentifier == ProcessInfo.processInfo.processIdentifier { return }
        let app = RunningApp(pid: running.processIdentifier, bundleID: running.bundleIdentifier,
                             name: running.localizedName ?? running.bundleIdentifier ?? "App",
                             isRegular: running.activationPolicy == .regular)
        let mode = activeMode()
        let now = Date()
        let action = StrictnessPolicy.action(
            for: event, app: app, mode: mode, exempt: exempt, allowedThisSession: allowedThisSession,
            lastQuitAt: app.bundleID.flatMap { lastQuitAt[$0] }, now: now)

        switch action {
        case .none:
            break
        case .quit:
            if let id = app.bundleID { lastQuitAt[id] = now }
            workspace.quit(pid: app.pid)
        case .showBanner:
            guard let id = app.bundleID else { return }
            let pid = app.pid
            banner.show(
                appName: app.name, modeName: mode.name,
                icon: running.icon ?? NSImage(named: NSImage.applicationIconName) ?? NSImage(),
                onHide: { [weak self] in self?.workspace.hide(pid: pid) },
                onAllow: { [weak self] in self?.allowedThisSession.insert(id) })
        }
    }
}
