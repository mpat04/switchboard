import AppKit
import Observation
import SwitchboardCore

/// The app's single source of truth: the mode library plus the switch engine that applies it.
@Observable @MainActor final class AppModel {
    private(set) var library: ModeLibrary
    /// The newest pending switch's target; nil when no switch is pending.
    var switchingTo: UUID? { switches.target }
    private var switches = SwitchTracker()
    private(set) var lastReport: SwitchReport?
    /// The unreadable-file notice wins; otherwise the last save failure, cleared by the next good save.
    var storeWarning: String? { loadWarning ?? saveWarning }
    private var loadWarning: String?
    private var saveWarning: String?
    private(set) var needsOnboarding: Bool
    /// Fires after every completed (non-superseded) switch.
    @ObservationIgnored var onModeSwitched: ((Mode) -> Void)?

    @ObservationIgnored private let store: ModeStore
    @ObservationIgnored private let wallpapers: WallpaperLibrary
    @ObservationIgnored private let engine: SwitchEngine
    @ObservationIgnored private let registersHotkeys: Bool
    @ObservationIgnored private let workspace: WorkspaceControlling
    @ObservationIgnored private let wallpaper: WallpaperControlling
    @ObservationIgnored private let appearance: AppearanceControlling
    @ObservationIgnored private var observer: SystemObserver?
    @ObservationIgnored private var strictnessGuard: StrictnessGuard?
    /// Decided once at launch: whether this session may write `modes.json` and delete wallpaper copies.
    @ObservationIgnored private let savesChanges: Bool
    @ObservationIgnored private let prunesWallpapers: Bool

    init(store: ModeStore = ModeStore(directory: AppPaths.root),
         wallpapers: WallpaperLibrary = WallpaperLibrary(directory: AppPaths.wallpapers),
         dock: DockControlling = LiveDock(),
         workspace: WorkspaceControlling = LiveWorkspace(),
         wallpaper: WallpaperControlling = LiveWallpaper(),
         appearance: AppearanceControlling = LiveAppearance(),
         registersHotkeys: Bool = true,
         startsSystemWatchers: Bool = true) {
        self.store = store
        self.wallpapers = wallpapers
        self.registersHotkeys = registersHotkeys
        self.workspace = workspace
        self.wallpaper = wallpaper
        self.appearance = appearance
        needsOnboarding = !UserDefaults.standard.bool(forKey: "hasCompletedOnboarding")
        engine = SwitchEngine(dock: dock, workspace: workspace, wallpaper: wallpaper, appearance: appearance,
                              exemptBundleIDs: Set(["com.apple.finder", Bundle.main.bundleIdentifier].compactMap { $0 }))

        let startup = StoreStartup.load(from: store)
        savesChanges = startup.savesChanges
        prunesWallpapers = startup.prunesWallpapers
        switch startup {
        case .loaded, .firstLaunch:
            loadWarning = nil
        case .recovered:
            loadWarning = "Your saved modes couldn't be read, so Switchboard started fresh. "
                + "The old file is kept in Application Support › Switchboard."
        case .readOnly:
            loadWarning = "Switchboard couldn't open its saved modes. Changes won't be saved until this is fixed."
        }
        if let loaded = startup.library {
            library = loaded
        } else {
            let home = HomeSnapshotter.makeHome(dock: dock, workspace: workspace, wallpapers: wallpapers,
                                                wallpaper: wallpaper, appearance: appearance)
            library = ModeLibrary(activeModeID: home.id, modes: [home])
            // First save without pruning: copies left from an earlier store are never deleted on the way in.
            persist(prune: false)   // no-op when read-only
        }
        syncHotkeys()
        if startsSystemWatchers { startWatchers(dock: dock, wallpaper: wallpaper, appearance: appearance) }
    }

    private func startWatchers(dock: DockControlling, wallpaper: WallpaperControlling,
                               appearance: AppearanceControlling) {
        let observer = SystemObserver(dock: dock, wallpaper: wallpaper, appearance: appearance) { [weak self] baseline, observed in
            self?.handleUserChange(baseline: baseline, observed: observed)
        }
        observer.start()
        self.observer = observer
        let guardian = StrictnessGuard(workspace: workspace, exempt: ["com.apple.finder"],
                                       activeMode: { [unowned self] in self.library.activeMode },
                                       isSwitching: { [unowned self] in self.isSwitchPending })
        guardian.start()
        strictnessGuard = guardian
    }

    /// Saves what the user changed by hand into the active mode.
    private func handleUserChange(baseline: SystemSnapshot, observed: SystemSnapshot) {
        guard !isSwitchPending else { return }
        let active = library.activeMode
        var observed = observed
        if observed.wallpaperURL != baseline.wallpaperURL, let url = observed.wallpaperURL {
            if let copy = try? wallpapers.importImage(at: url) { observed.wallpaperURL = copy }
            else { observed.wallpaperURL = baseline.wallpaperURL }   // import failed: skip the wallpaper change
        }
        guard let updated = AutosaveReconciler.reconcile(mode: active, baseline: baseline, observed: observed,
                                                         appName: { workspace.appName(bundleID: $0) ?? $0 })
        else { return }
        update(updated)
    }

    // MARK: Switching

    /// True from the first switch request until the last one finishes (overlapping requests included).
    private var isSwitchPending: Bool { switches.isPending || engine.isSwitching }

    func switchTo(_ id: UUID) async {
        guard let mode = library.modes.first(where: { $0.id == id }) else { return }
        // Leaving a mode that has no wallpaper (Home when its first-launch snapshot found none):
        // save the one on screen, so switching back restores it.
        if id != library.activeModeID,
           let leaving = library.modes.first(where: { $0.id == library.activeModeID }),
           let filled = WallpaperCapture.filling(leaving, current: wallpaper.current(), library: wallpapers) {
            update(filled)
        }
        let ticket = switches.begin(id)
        if ticket.suspendsObserver { observer?.suspend() }
        defer {
            // Only the last pending switch resumes watching; an older one never clears a newer target.
            if switches.end(ticket) { observer?.resume() }
        }
        let report = await engine.switchTo(mode)
        guard !report.superseded else { return }
        // The mode may have been deleted while its switch ran: Home stands in.
        library.activeModeID = library.modes.contains { $0.id == id } ? id : library.home.id
        persist()
        lastReport = report
        strictnessGuard?.modeDidSwitch(quit: report.quitBundleIDs)
        onModeSwitched?(library.modes.first { $0.id == id } ?? mode)
    }

    // MARK: Editing

    @discardableResult
    func addMode(name: String, symbol: String?) -> UUID {
        var mode = Mode.newCustom(name: name)
        mode.symbol = symbol
        library.add(mode)
        persist()
        return mode.id
    }

    /// Home is refused. Deleting the active mode switches to Home first.
    func deleteMode(_ id: UUID) async {
        guard let mode = library.modes.first(where: { $0.id == id }), !mode.isHome else { return }
        if library.activeModeID == id { await switchTo(library.home.id) }
        // The switch to Home may have been superseded; never leave the deleted mode active.
        if library.activeModeID == id { library.activeModeID = library.home.id }
        library.remove(id)
        persist()
        syncHotkeys()
    }

    func update(_ mode: Mode) {
        let live = library.modes.first { $0.id == mode.id }.flatMap {
            LiveAppearanceEdit.target(old: $0, new: mode, activeModeID: library.activeModeID,
                                      isSwitching: isSwitchPending)
        }
        library.update(mode)
        persist()
        syncHotkeys()
        // Light/dark on the active mode takes effect now. The watcher then sees the same value the mode
        // already holds, so nothing else changes.
        if let live { Task { try? await appearance.set(live) } }
    }

    /// Copies `source` into the wallpaper library; nil clears the mode's wallpaper.
    func setWallpaper(_ source: URL?, for id: UUID) throws {
        guard var mode = library.modes.first(where: { $0.id == id }) else { return }
        mode.wallpaperURL = try source.map { try wallpapers.importImage(at: $0) }
        update(mode)
    }

    func completeOnboarding() {
        UserDefaults.standard.set(true, forKey: "hasCompletedOnboarding")
        needsOnboarding = false
    }

    func resolvedAppURL(_ bundleID: String) -> URL? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
    }

    // MARK: Persistence

    /// Saves, then deletes wallpaper copies that neither a mode nor a moved-aside `modes.corrupt-*.json`
    /// references. Does nothing in a read-only session; never prunes after a failed load.
    private func persist(prune: Bool = true) {
        guard savesChanges else { return }
        do {
            try store.save(library)
            saveWarning = nil
            if prune && prunesWallpapers {
                try wallpapers.removeUnreferenced(keeping: library.referencedWallpapers,
                                                  mentionedIn: store.quarantinedContents())
            }
        } catch {
            saveWarning = "Your changes couldn't be saved: \(error.localizedDescription)"
        }
    }

    private func syncHotkeys() {
        guard registersHotkeys else { return }
        HotkeyRegistrar.sync(library.modes) { [weak self] id in
            Task { await self?.switchTo(id) }
        }
    }
}
