import Foundation

public struct SwitchReport: Equatable, Sendable {
    /// Mode apps that are not installed; left out of the Dock and not launched.
    public var missingApps: [String] = []
    /// Steps that failed, as "<Step>: <reason>". The other steps still ran.
    public var failedSteps: [String] = []
    /// True when a newer switch request replaced this one before it started.
    public var superseded = false
    /// Bundle IDs of apps the switch asked to quit (Quit and Strict block modes).
    public var quitBundleIDs: [String] = []

    public init(missingApps: [String] = [], failedSteps: [String] = [], superseded: Bool = false,
                quitBundleIDs: [String] = []) {
        self.missingApps = missingApps
        self.failedSteps = failedSteps
        self.superseded = superseded
        self.quitBundleIDs = quitBundleIDs
    }
}

/// Applies a mode to the Mac, one switch at a time.
@MainActor public final class SwitchEngine {
    public private(set) var isSwitching = false
    /// Number of `switchTo` calls so far; the latest one wins when several wait.
    private(set) var requestCount = 0
    private var inFlight: Task<SwitchReport, Never>?

    private let dock: DockControlling
    private let workspace: WorkspaceControlling
    private let wallpaper: WallpaperControlling
    private let appearance: AppearanceControlling
    private let exemptBundleIDs: Set<String>

    public init(dock: DockControlling, workspace: WorkspaceControlling, wallpaper: WallpaperControlling,
                appearance: AppearanceControlling, exemptBundleIDs: Set<String>) {
        self.dock = dock
        self.workspace = workspace
        self.wallpaper = wallpaper
        self.appearance = appearance
        self.exemptBundleIDs = exemptBundleIDs
    }

    /// Waits for any running switch; if a newer request arrived meanwhile, this one is dropped (`superseded`).
    public func switchTo(_ mode: Mode) async -> SwitchReport {
        requestCount += 1
        let ticket = requestCount
        while let running = inFlight {
            _ = await running.value
            if ticket != requestCount { return SwitchReport(superseded: true) }
        }
        isSwitching = true
        let task = Task { [self] in
            let report = await perform(mode)
            // Cleared inside the task so waiters never see a finished task as still in flight.
            inFlight = nil
            isSwitching = false
            return report
        }
        inFlight = task
        return await task.value
    }

    private func perform(_ mode: Mode) async -> SwitchReport {
        var report = SwitchReport()

        // 1. Dock
        do {
            report.missingApps = try dock.setApps(mode.apps)
        } catch {
            report.failedSteps.append("Dock: \(error.localizedDescription)")
        }

        // 2. Apps outside the mode (Home restricts nothing)
        let modeIDs = Set(mode.apps.map(\.bundleID))
        let running = workspace.runningApps()
        if !mode.isHome {
            for app in running where app.isRegular {
                guard let id = app.bundleID, !exemptBundleIDs.contains(id), !modeIDs.contains(id) else { continue }
                switch mode.strictness {
                case .justHide, .gentleGuard: workspace.hide(pid: app.pid)
                case .quit, .strictBlock:
                    workspace.quit(pid: app.pid)
                    report.quitBundleIDs.append(id)
                }
            }
        }

        // 3. Launch openOnSwitch apps that aren't running yet
        let runningIDs = Set(running.compactMap(\.bundleID))
        for app in mode.apps where app.openOnSwitch
            && !runningIDs.contains(app.bundleID) && !report.missingApps.contains(app.bundleID) {
            do {
                try await workspace.launch(bundleID: app.bundleID)
            } catch {
                report.failedSteps.append("Open \(app.name): \(error.localizedDescription)")
            }
        }

        // 4. Wallpaper
        if let url = mode.wallpaperURL {
            do {
                try wallpaper.set(url)
            } catch {
                report.failedSteps.append("Wallpaper: \(error.localizedDescription)")
            }
        }

        // 5. Appearance
        if appearance.current() != mode.appearance {
            do {
                try await appearance.set(mode.appearance)
            } catch {
                report.failedSteps.append("Appearance: \(error.localizedDescription)")
            }
        }
        return report
    }
}
