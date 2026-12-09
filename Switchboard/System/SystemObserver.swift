import Foundation
import SwitchboardCore

/// Watches the Dock, wallpaper and appearance for changes the user makes while a mode is active.
/// Everything is read-only. While suspended (a switch is running or settling) nothing is reported,
/// and when watching resumes the baseline is re-read so Switchboard's own changes are never saved.
@MainActor final class SystemObserver {
    private let dock: DockControlling
    private let wallpaper: WallpaperControlling
    private let appearance: AppearanceControlling
    private let onUserChange: @MainActor (_ baseline: SystemSnapshot, _ observed: SystemSnapshot) -> Void

    private var baseline: SystemSnapshot
    private var isWatching = false
    private var pollTasks: [Task<Void, Never>] = []
    private var settleTask: Task<Void, Never>?
    private var themeObserver: NSObjectProtocol?

    init(dock: DockControlling, wallpaper: WallpaperControlling, appearance: AppearanceControlling,
         onUserChange: @escaping @MainActor (_ baseline: SystemSnapshot, _ observed: SystemSnapshot) -> Void) {
        self.dock = dock
        self.wallpaper = wallpaper
        self.appearance = appearance
        self.onUserChange = onUserChange
        self.baseline = SystemSnapshot(dockBundleIDs: dock.appBundleIDs(),
                                       wallpaperURL: wallpaper.current(),
                                       appearance: appearance.current())
    }

    func snapshot() -> SystemSnapshot {
        SystemSnapshot(dockBundleIDs: dock.appBundleIDs(), wallpaperURL: wallpaper.current(),
                       appearance: appearance.current())
    }

    /// baseline = snapshot(); begin watching.
    func start() {
        settleTask?.cancel()
        settleTask = nil
        baseline = snapshot()
        beginWatching()
    }

    /// A switch is starting: ignore everything until `resume`.
    func suspend() {
        settleTask?.cancel()
        settleTask = nil
        stopWatching()
    }

    /// After the settle period: baseline = snapshot(), watch again.
    func resume(settle: Duration = .seconds(3)) {
        stopWatching()
        settleTask?.cancel()
        settleTask = Task { [weak self] in
            try? await Task.sleep(for: settle)
            guard !Task.isCancelled, let self else { return }
            self.settleTask = nil
            self.baseline = self.snapshot()
            self.beginWatching()
        }
    }

    // MARK: - Watching

    private func beginWatching() {
        stopWatching()
        isWatching = true
        pollTasks = [
            poll(every: .seconds(2)) { [weak self] in self?.checkDockAndAppearance() },
            poll(every: .seconds(5)) { [weak self] in self?.checkWallpaper() },
        ]
        themeObserver = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("AppleInterfaceThemeChangedNotification"), object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkDockAndAppearance() }
        }
    }

    private func stopWatching() {
        isWatching = false
        pollTasks.forEach { $0.cancel() }
        pollTasks = []
        if let themeObserver { DistributedNotificationCenter.default().removeObserver(themeObserver) }
        themeObserver = nil
    }

    private func poll(every interval: Duration, _ action: @escaping @MainActor () -> Void) -> Task<Void, Never> {
        Task {
            while !Task.isCancelled {
                try? await Task.sleep(for: interval)
                if Task.isCancelled { break }
                action()
            }
        }
    }

    private func checkDockAndAppearance() {
        guard isWatching else { return }
        var observed = baseline
        // An empty read (Dock restarting) keeps the baseline, as AutosaveReconciler would ignore it anyway.
        let ids = dock.appBundleIDs()
        if !ids.isEmpty { observed.dockBundleIDs = ids }
        observed.appearance = appearance.current()
        report(observed)
    }

    private func checkWallpaper() {
        guard isWatching else { return }
        var observed = baseline
        // nil (display reconfiguring, non-image wallpaper) keeps the baseline; see AutosaveReconciler.
        if let url = wallpaper.current() { observed.wallpaperURL = url }
        report(observed)
    }

    private func report(_ observed: SystemSnapshot) {
        guard observed != baseline else { return }
        let previous = baseline
        baseline = observed
        onUserChange(previous, observed)
    }
}
