import AppKit
import Observation
import SwitchboardCore

/// The app's single source of truth: the mode library plus the switch engine that applies it.
@Observable @MainActor final class AppModel {
    private(set) var library: ModeLibrary
    /// Non-nil while a switch to that mode runs.
    private(set) var switchingTo: UUID?
    private(set) var lastReport: SwitchReport?
    /// The unreadable-file notice wins; otherwise the last save failure, cleared by the next good save.
    var storeWarning: String? { loadWarning ?? saveWarning }
    private var loadWarning: String?
    private var saveWarning: String?
    private(set) var needsOnboarding: Bool
    /// Tasks 9 and 10 hook in here.
    @ObservationIgnored var onModeSwitched: ((Mode) -> Void)?

    @ObservationIgnored private let store: ModeStore
    @ObservationIgnored private let wallpapers: WallpaperLibrary
    @ObservationIgnored private let engine: SwitchEngine
    @ObservationIgnored private let registersHotkeys: Bool

    init(store: ModeStore = ModeStore(directory: AppPaths.root),
         wallpapers: WallpaperLibrary = WallpaperLibrary(directory: AppPaths.wallpapers),
         dock: DockControlling = LiveDock(),
         workspace: WorkspaceControlling = LiveWorkspace(),
         wallpaper: WallpaperControlling = LiveWallpaper(),
         appearance: AppearanceControlling = LiveAppearance(),
         registersHotkeys: Bool = true) {
        self.store = store
        self.wallpapers = wallpapers
        self.registersHotkeys = registersHotkeys
        needsOnboarding = !UserDefaults.standard.bool(forKey: "hasCompletedOnboarding")
        engine = SwitchEngine(dock: dock, workspace: workspace, wallpaper: wallpaper, appearance: appearance,
                              exemptBundleIDs: Set(["com.apple.finder", Bundle.main.bundleIdentifier].compactMap { $0 }))

        var loaded: ModeLibrary?
        var warning: String?
        do {
            loaded = try store.load()
        } catch {
            warning = "Your saved modes couldn't be read, so Switchboard started fresh. "
                + "The old file is kept in Application Support › Switchboard."
        }
        if let loaded {
            library = loaded
        } else {
            let home = HomeSnapshotter.makeHome(dock: dock, workspace: workspace, wallpapers: wallpapers,
                                                wallpaper: wallpaper, appearance: appearance)
            library = ModeLibrary(activeModeID: home.id, modes: [home])
        }
        loadWarning = warning
        // No pruning here: a kept-aside file may still reference wallpaper copies.
        if loaded == nil { persist(prune: false) }
        syncHotkeys()
    }

    // MARK: Switching

    func switchTo(_ id: UUID) async {
        guard let mode = library.modes.first(where: { $0.id == id }) else { return }
        switchingTo = id
        let report = await engine.switchTo(mode)
        // A superseded request leaves `switchingTo` to the newer one.
        guard !report.superseded else { return }
        library.activeModeID = id
        persist()
        lastReport = report
        onModeSwitched?(library.modes.first { $0.id == id } ?? mode)
        switchingTo = nil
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
        library.remove(id)
        persist()
        syncHotkeys()
    }

    func update(_ mode: Mode) {
        library.update(mode)
        persist()
        syncHotkeys()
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

    /// Saves, then deletes wallpaper copies no mode references any more.
    private func persist(prune: Bool = true) {
        do {
            try store.save(library)
            saveWarning = nil
            if prune { try wallpapers.removeUnreferenced(keeping: library.referencedWallpapers) }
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
