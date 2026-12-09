# Switchboard v1 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A native macOS 26 menu bar app that switches the Mac between user-defined workspace modes (Dock apps, hidden/quit apps, launched apps, wallpaper, light/dark).

**Architecture:** All decision-making logic (model, JSON storage, Dock plist transform, switch orchestration, strictness policy, autosave reconciliation) lives in a local Swift package `SwitchboardCore`, written against small protocols ("ports") for the Dock, running apps, wallpaper and appearance, and tested with fakes via `swift test`. The Xcode app target holds the live adapters for those ports plus the SwiftUI UI (`MenuBarExtra`, editor window, guard banner). One `@Observable` `AppModel` wires them together.

**Tech Stack:** Swift 6.2 (strict concurrency), SwiftUI + AppKit, Swift Testing, `KeyboardShortcuts` (sindresorhus, SPM), CFPreferences, NSWorkspace, NSAppleScript.

**Spec:** `2026-12-09-switchboard-spec.md` (project root)

## Global Constraints

- Deployment target: **macOS 26.0**. Xcode 27.2 is installed.
- **Not sandboxed.** Hardened runtime on, with entitlement `com.apple.security.automation.apple-events` = YES.
- `Info.plist`: `LSUIElement` = YES (menu bar only, no Dock icon); `NSAppleEventsUsageDescription` = "Switchboard switches between light and dark mode for you."
- Persistence: JSON in `~/Library/Application Support/Switchboard/modes.json`.
- Wallpapers (user decision, 2026-12-09): every wallpaper a mode stores is a **copy** in `~/Library/Application Support/Switchboard/Wallpapers/<UUID>.<ext>`, made when picked, snapshotted or autosaved. Copies no mode references are deleted after each save.
- Before **any** write to `com.apple.dock`, the app copies `~/Library/Preferences/com.apple.dock.plist` to `~/Library/Application Support/Switchboard/DockBackups/com.apple.dock-<ISO8601>.plist` (keep the newest 20). Before the first manual Dock experiment, a copy also goes to `backups/` in the project (gitignored).
- Dock rewrite touches **only** `persistent-apps`. `persistent-others` (folders/stacks such as Downloads) and Trash are never written.
- Home: created on first launch from a snapshot; cannot be deleted; never restricts (no hide, no quit, no guard).
- New modes default to strictness **Hide + gentle guard**.
- Never hide, quit or guard: Finder (`com.apple.finder`), Switchboard itself, and any app whose `activationPolicy != .regular`.
- Quitting uses `NSRunningApplication.terminate()` (never `forceTerminate()`), so normal save prompts appear.
- Banner copy, exactly: `"<App> isn't in <Mode> mode"`, buttons **Hide again** / **Allow this session**.
- Out of scope for v1: Focus, window layouts, Spaces, widgets, App Store, launch-at-login.
- Agent rules from the spec: stay inside the project folder; show the user before deleting, overwriting or renaming existing files; summarize after each task.

## Review Focus

1. **A mode lists an app that was uninstalled or moved.** Switching skips it (no broken Dock tile, no launch error dialog), and the editor marks it "Not found". Test in Task 4 and Task 6.
2. **`modes.json` is unreadable (corrupt, newer schema).** The app must not silently re-snapshot Home over the user's modes: move the bad file aside to `modes.corrupt-<ISO8601>.json`, then start fresh, and say so in the menu. Test in Task 3.
3. **A hotkey or menu click arrives while a switch is still running.** Switches are serialized (the later request wins after the current one finishes), and no autosave fires from a half-applied state. Test in Task 6 and Task 9.
4. **Strict block on an app with unsaved changes, where the user cancels the save prompt.** The re-quit must not loop: at most one `terminate()` per app per 10 s. Test in Task 10.
5. **The active mode is deleted, or its wallpaper file is deleted.** Deleting the active mode switches to Home; a missing wallpaper file is skipped (other screens/steps still apply). Test in Task 6 and Task 8.

---

## File Structure

```
switchboard/
├─ 2026-12-09-switchboard-spec.md          (existing, untouched)
├─ README.md   .gitignore   backups/ (gitignored)
├─ Switchboard.xcodeproj/                  hand-written; uses folder-synchronized groups
├─ Switchboard/                            app target
│  ├─ App/       SwitchboardApp.swift, AppModel.swift
│  ├─ MenuBar/   MenuBarContent.swift
│  ├─ Editor/    EditorView.swift, ModeDetailView.swift, AppListSection.swift, WallpaperField.swift
│  ├─ Guard/     StrictnessGuard.swift, GuardBannerPanel.swift, GuardBannerView.swift
│  ├─ System/    LiveDock.swift, DockBackup.swift, LiveWorkspace.swift, LiveWallpaper.swift,
│  │             LiveAppearance.swift, SystemObserver.swift
│  ├─ Hotkeys/   HotkeyRegistrar.swift
│  └─ Info.plist, Switchboard.entitlements, Assets.xcassets
└─ Packages/SwitchboardCore/
   ├─ Package.swift                        swift-tools-version 6.2, platforms [.macOS(.v26)]
   ├─ Sources/SwitchboardCore/
   │  ├─ Model/       Mode.swift, ModeLibrary.swift
   │  ├─ Storage/     ModeStore.swift, WallpaperLibrary.swift
   │  ├─ Dock/        DockTile.swift, DockLayout.swift
   │  ├─ Switching/   Ports.swift, SwitchEngine.swift, HomeSnapshotter.swift
   │  ├─ Strictness/  StrictnessPolicy.swift
   │  └─ Autosave/    AutosaveReconciler.swift
   └─ Tests/SwitchboardCoreTests/          one test file per source file above
```

Commands used throughout:
- Core tests: `swift test --package-path Packages/SwitchboardCore`
- App build: `xcodebuild -project Switchboard.xcodeproj -scheme Switchboard -configuration Debug -derivedDataPath build build`

---

## Day 1 — Engine

### Task 0: Prerequisites (user)

- [ ] Xcode license is not yet accepted (`xcodebuild` refuses to run). User runs `sudo xcodebuild -license accept` in Terminal.
- [ ] Verify: `xcodebuild -version` prints `Xcode 27.2` with no license error.

### Task 1: Repo, Xcode project, package skeleton

**Files:** Create `.gitignore`, `README.md` (stub), `Switchboard.xcodeproj/project.pbxproj`, `Switchboard.xcodeproj/xcshareddata/xcschemes/Switchboard.xcscheme`, `Switchboard/App/SwitchboardApp.swift`, `Switchboard/Info.plist`, `Switchboard/Switchboard.entitlements`, `Switchboard/Assets.xcassets`, `Packages/SwitchboardCore/Package.swift`, `Packages/SwitchboardCore/Sources/SwitchboardCore/SwitchboardCore.swift`, `Packages/SwitchboardCore/Tests/SwitchboardCoreTests/SmokeTests.swift`.

**Interfaces:** Produces the `Switchboard` scheme and the `SwitchboardCore` library product linked into the app.

- [ ] `git init`, `.gitignore` covering `build/`, `backups/`, `.DS_Store`, `xcuserdata/`, `.swiftpm/`, `DerivedData/`.
- [ ] Project: one macOS app target `Switchboard`, bundle ID `io.github.mpat04.Switchboard` (user may override), Swift 6 language mode, `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`, hardened runtime, `ENABLE_APP_SANDBOX = NO`, Global Constraints' Info.plist keys and entitlement. Local package reference to `Packages/SwitchboardCore`; remote package `https://github.com/sindresorhus/KeyboardShortcuts` from `2.0.0`.
- [ ] `SwitchboardApp` shows a `MenuBarExtra("Switchboard", systemImage: "switch.2")` with a Quit item.
- [ ] Smoke test `@Test func packageBuilds() { #expect(SwitchboardCore.version == "1.0") }`.
- [ ] Verify: core tests PASS; app build prints `** BUILD SUCCEEDED **`; launching `build/Build/Products/Debug/Switchboard.app` shows the menu bar icon and no Dock icon.
- [ ] `gh repo create switchboard --private --source . --remote origin`, commit `chore: project skeleton`, push.

### Task 2: Risk spike — Dock, wallpaper, appearance on macOS 26 (spec "check early")

Throwaway script `scripts/spike.swift` (kept in repo for reference). Read-only first; one controlled write.

- [ ] Copy `~/Library/Preferences/com.apple.dock.plist` to `backups/com.apple.dock-<timestamp>.plist`.
- [ ] Dump `persistent-apps` and `persistent-others` via `CFPreferencesCopyAppValue(..., "com.apple.dock")`: record the keys of one app tile (`tile-type`, `tile-data.bundle-identifier`, `tile-data.file-data._CFURLString`, `_CFURLStringType`, `file-label`, and any new keys) and how spacers look.
- [ ] Round-trip write: set `persistent-apps` to the **identical** value, `CFPreferencesAppSynchronize`, `killall Dock`; confirm the Dock comes back unchanged and the plist re-reads equal.
- [ ] Read `NSWorkspace.shared.desktopImageURL(for:)` for every screen with a static image and with a dynamic/system wallpaper; note what comes back.
- [ ] Read appearance (`UserDefaults(suiteName: UserDefaults.globalDomain)` key `AppleInterfaceStyle`) and toggle via System Events AppleScript; confirm the Automation prompt appears once.
- [ ] Write findings into `docs/notes/macos26-findings.md`, commit `docs: macOS 26 spike findings`. **Stop and report to the user**; if the tile format differs from what Task 4 assumes, adjust Task 4 before continuing.

### Task 3: Model and JSON storage

**Files:** `Model/Mode.swift`, `Model/ModeLibrary.swift`, `Storage/ModeStore.swift`, `Storage/WallpaperLibrary.swift`, tests `ModeTests.swift`, `ModeStoreTests.swift`, `WallpaperLibraryTests.swift`.

**Interfaces — Produces:**
```swift
public enum Appearance: String, Codable, Sendable { case light, dark }
public enum Strictness: String, Codable, Sendable, CaseIterable { case justHide, gentleGuard, quit, strictBlock }
public struct Hotkey: Codable, Equatable, Sendable { public var carbonKeyCode: Int; public var carbonModifiers: Int }
public struct ModeApp: Codable, Equatable, Identifiable, Sendable {
  public var bundleID: String; public var name: String; public var openOnSwitch: Bool
  public var id: String { bundleID }
}
public struct Mode: Codable, Equatable, Identifiable, Sendable {
  public var id: UUID; public var name: String; public var isHome: Bool
  public var apps: [ModeApp]            // array order IS the Dock position
  public var wallpaperURL: URL?; public var appearance: Appearance
  public var hotkey: Hotkey?; public var strictness: Strictness
  public static func newCustom(name: String) -> Mode   // strictness .gentleGuard, no apps
}
public struct ModeLibrary: Codable, Equatable, Sendable {
  public static let currentSchema = 1
  public var schemaVersion: Int; public var activeModeID: UUID; public var modes: [Mode]
  public var home: Mode { get }; public var activeMode: Mode { get }   // falls back to home
}
public enum ModeStoreError: Error, Equatable { case unreadable(movedTo: URL) }
public struct WallpaperLibrary: Sendable {
  public init(directory: URL)            // live: Application Support/Switchboard/Wallpapers
  public func contains(_ url: URL) -> Bool
  public func importImage(at source: URL) throws -> URL   // already inside → same URL; else copy to <UUID>.<ext>
  public func removeUnreferenced(keeping referenced: Set<URL>) throws
}
public struct ModeStore: Sendable {
  public init(directory: URL)            // live: Application Support/Switchboard
  public func load() throws -> ModeLibrary?   // nil = no file yet (first launch)
  public func save(_ library: ModeLibrary) throws   // atomic write, pretty-printed, sorted keys
}
```

- [ ] Tests (temp directory per test): `roundTripsLibrary` (save then load returns equal value); `loadReturnsNilWhenNoFile`; `newCustomDefaultsToGentleGuard`; `corruptFileIsMovedAsideAndThrows` (write `"{not json"`, expect `.unreadable(movedTo:)` whose file name starts `modes.corrupt-` and exists, and `modes.json` no longer exists); `newerSchemaIsTreatedAsUnreadable` (`schemaVersion: 2`); `activeModeFallsBackToHomeForUnknownID`; `importCopiesIntoLibrary` (new URL inside the directory, same bytes, source untouched); `importOfLibraryFileReturnsSameURL`; `importOfMissingFileThrows`; `removeUnreferencedDeletesOnlyOrphans`.
- [ ] Run → FAIL; implement; run → PASS; commit `feat(core): mode model and JSON store`.

### Task 4: Dock layout transform

**Files:** `Dock/DockTile.swift`, `Dock/DockLayout.swift`, tests `DockLayoutTests.swift` with a synthetic fixture built from Task 2's recorded key shape (no real user data in the repo).

**Interfaces — Produces:**
```swift
public typealias DockEntry = [String: Any]
public enum DockTile {
  public static func bundleID(of entry: DockEntry) -> String?      // nil for spacers / non-app tiles
  public static func make(bundleID: String, appURL: URL, label: String) -> DockEntry
}
public enum DockLayout {
  public static func appBundleIDs(in persistentApps: [DockEntry]) -> [String]
  /// Mode order; reuses the existing entry dict when the bundle ID is already in the Dock;
  /// otherwise calls `resolve`; apps `resolve` can't find (nil) are skipped.
  public static func persistentApps(for apps: [ModeApp], current: [DockEntry],
                                    resolve: (String) -> URL?) -> (entries: [DockEntry], missing: [String])
}
```

- [ ] Tests: `ordersEntriesByMode`; `reusesExistingEntryVerbatim` (compare an extra unknown key survives); `synthesizesTileForAppNotInDock` (fields equal the Task 2 shape: `tile-type` `"file-tile"`, `file-data._CFURLStringType` 15 with a trailing-slash file URL, `file-type` 41, `file-label`, `bundle-identifier`; see `docs/notes/macos26-findings.md`); `skipsAndReportsMissingApps` (Review Focus 1); `spacersAreDropped`; `appBundleIDsIgnoresSpacers`.
- [ ] Run → FAIL; implement; run → PASS; commit `feat(core): Dock persistent-apps transform`.

### Task 5: Ports and live system adapters

**Files:** core `Switching/Ports.swift`; app `System/LiveDock.swift`, `System/DockBackup.swift`, `System/LiveWorkspace.swift`, `System/LiveWallpaper.swift`, `System/LiveAppearance.swift`.

**Interfaces — Produces (core):**
```swift
public struct RunningApp: Equatable, Sendable { public var pid: Int32; public var bundleID: String?; public var name: String; public var isRegular: Bool }
public protocol DockControlling { func appBundleIDs() -> [String]; func setApps(_ apps: [ModeApp]) throws -> [String] /* missing */ }
public protocol WorkspaceControlling {
  func runningApps() -> [RunningApp]; func hide(pid: Int32); func quit(pid: Int32)
  func launch(bundleID: String) async throws; func appName(bundleID: String) -> String?
}
public protocol WallpaperControlling { func current() -> URL?; func set(_ url: URL) throws }   // all screens
public protocol AppearanceControlling { func current() -> Appearance; func set(_ appearance: Appearance) throws }
public struct SystemSnapshot: Equatable, Sendable { public var dockBundleIDs: [String]; public var wallpaperURL: URL?; public var appearance: Appearance }
```

- [ ] `LiveDock.setApps`: `DockBackup.backUp()` → read current via `CFPreferencesCopyAppValue` → `DockLayout.persistentApps` → `CFPreferencesSetAppValue("persistent-apps", …, "com.apple.dock")` → `CFPreferencesAppSynchronize` → run `/usr/bin/killall Dock`. Reads call `CFPreferencesAppSynchronize` first (avoid cached values).
- [ ] `DockBackup.backUp()` writes to `Application Support/Switchboard/DockBackups/`, prunes to newest 20.
- [ ] `LiveWallpaper.set` iterates `NSScreen.screens`; throws if the file doesn't exist (caller skips). `LiveAppearance.set` runs `tell application "System Events" to tell appearance preferences to set dark mode to <bool>` via `NSAppleScript`.
- [ ] Verify: app build succeeds. Manual check via a temporary debug menu item "Re-apply current Dock" (calls `setApps` with the current Dock's apps): backup file appears, Dock restarts unchanged. Remove the debug item before commit.
- [ ] Commit `feat: live Dock, workspace, wallpaper and appearance adapters`.

### Task 6: Home snapshot and switch engine

**Files:** core `Switching/HomeSnapshotter.swift`, `Switching/SwitchEngine.swift`, tests `SwitchEngineTests.swift`, `HomeSnapshotterTests.swift` (with in-memory fakes recording calls in order).

**Interfaces — Produces:**
```swift
public enum HomeSnapshotter {
  /// Wallpaper: imported into `wallpapers` if the current file exists; nil if it is missing (Task 2 finding).
  public static func makeHome(dock: DockControlling, workspace: WorkspaceControlling, wallpapers: WallpaperLibrary,
                              wallpaper: WallpaperControlling, appearance: AppearanceControlling) -> Mode
}
public struct SwitchReport: Equatable, Sendable { public var missingApps: [String]; public var failedSteps: [String] }
@MainActor public final class SwitchEngine {
  public init(dock: DockControlling, workspace: WorkspaceControlling, wallpaper: WallpaperControlling,
              appearance: AppearanceControlling, exemptBundleIDs: Set<String>)  // Finder + self
  public private(set) var isSwitching: Bool
  public func switchTo(_ mode: Mode) async -> SwitchReport   // serialized; see below
}
```

- [ ] Order (spec): (1) `dock.setApps`, (2) for each running regular non-exempt app not in mode: `.justHide`/`.gentleGuard` → `hide`, `.quit`/`.strictBlock` → `quit`; Home → nothing, (3) `launch` each `openOnSwitch` app, (4) wallpaper if set and exists, (5) appearance. A failing step is recorded in `failedSteps` and the rest continue.
- [ ] Serialization: a call made while `isSwitching` waits for the running switch, and only the latest pending request runs (intermediate ones are dropped).
- [ ] Tests: `homeSnapshotCapturesDockWallpaperAppearance` (Home `isHome`, apps in Dock order, `openOnSwitch` false, wallpaper is a copy inside the library); `homeSnapshotWithDeletedWallpaperHasNoWallpaper`; `stepsRunInSpecOrder`; `homeNeverHidesOrQuits`; `hidesAppsOutsideModeByDefault`; `quitStrictnessQuitsInsteadOfHiding`; `neverTouchesExemptOrNonRegularApps`; `launchesOnlyOpenOnSwitchApps`; `missingWallpaperIsSkippedNotFatal`; `missingAppsReported`; `concurrentSwitchesRunLatestOnly` (A running, B then C requested → runs A then C).
- [ ] Run → FAIL; implement; run → PASS; commit `feat(core): Home snapshot and switch engine`.

## Day 2 — Experience

### Day 2 shared rules (every Day 2 task)

- **Safety on this Mac:** the app is developed on the user's real Mac. Never switch it into a non-Home mode, never quit or hide the user's apps, never set the wallpaper, and never write the Dock except through code paths the task's unit tests exercise with fakes. Launching the built app is fine: first launch only *reads* the Dock/wallpaper/appearance to snapshot Home and writes `~/Library/Application Support/Switchboard/modes.json`. A switch to Home is safe (Dock already matches → no write; Home hides nothing).
- **Build:** `xcodebuild -project Switchboard.xcodeproj -scheme Switchboard -configuration Debug -derivedDataPath build build` must print `** BUILD SUCCEEDED **` with no new Swift warnings. Core: `swift test --package-path Packages/SwitchboardCore` all green.
- **Visual check:** every task that adds UI registers its views in the snapshot harness (Task 7) and renders them: `build/Build/Products/Debug/Switchboard.app/Contents/MacOS/Switchboard --render-snapshots /tmp/sb-snapshots` → PNGs in light and dark. Look at them (Read the PNGs) and fix anything misaligned, clipped or off-theme before committing. Don't commit the PNGs.
- App target uses `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`; new folders under `Switchboard/` are picked up automatically (folder-synchronized group) — never edit `project.pbxproj` to add files.

### Design system (user goal: clean animation, smooth onboarding, simple elegant theme, menu bar app, good icon)

- **Native and quiet.** System font (SF Pro) only, sentence-case copy, SF Symbols for every UI glyph, no emoji, no custom fonts, no gradients in UI (the app icon is the only gradient).
- **One accent.** `Color.accentColor` (asset `AccentColor`: `#0D9488` light, `#2DD4BF` dark). Everything else uses semantic system colours (`.primary`, `.secondary`, `.tertiary`, `Color(nsColor: .separatorColor)`). Accent marks only: the active mode, primary buttons, selection.
- **Surfaces.** Standard window backgrounds; Liquid Glass (`.glassEffect`) only for floating UI (guard banner).
- **`Theme` (Task 7, `Switchboard/Theme/Theme.swift`):** `Theme.Spacing` = 4, 8, 12, 16, 24, 32 (`xs…xxl`); `Theme.Radius` row 8, card 12, panel 18; `Theme.Motion.quick = .snappy(duration: 0.18)`, `.standard = .smooth(duration: 0.28)`, `.emphasized = .spring(response: 0.38, dampingFraction: 0.86)`; `Theme.Motion.resolve(_ animation: Animation, reduceMotion: Bool) -> Animation` returns `.easeInOut(duration: 0.15)` when reduce motion is on. Every animation in the app goes through `resolve` with `@Environment(\.accessibilityReduceMotion)`; under reduce motion, slide/scale transitions become `.opacity`.
- **Motion meaning:** state changes animate (never instant), exits are faster than entrances, nothing loops forever, nothing animates on a timer except the banner's auto-dismiss.
- **Mode symbols:** `Theme.modeSymbols` = `["house.fill", "briefcase.fill", "laptopcomputer", "book.fill", "graduationcap.fill", "paintbrush.pointed.fill", "camera.fill", "music.note", "gamecontroller.fill", "cup.and.saucer.fill", "leaf.fill", "moon.fill", "sun.max.fill", "figure.run", "hammer.fill", "chart.bar.fill"]`.
- **Menu bar icon:** `MenuBarIcon.image` — an 18×18 pt template `NSImage` drawn in code matching the app icon: three horizontal tracks (1.5 pt lines, x 2…16 pt, at y 4.5 / 9 / 13.5 pt) with filled 5 pt knobs at 28 % / 68 % / 44 % of the track, the track line broken 1 pt either side of each knob. `isTemplate = true`, accessibility description "Switchboard".
- **Accessibility:** every icon-only button has a label/help; text never below 11 pt; hover states on clickable rows; keyboard: Return triggers default buttons, Escape cancels sheets/dialogs.

### Task 7: Theme, AppModel, menu bar panel, hotkeys, windows, snapshot harness

**Files:**
- Core: modify `Model/Mode.swift`; create `Model/ModeLibrary+Editing.swift`; tests `ModeEditingTests.swift`, extend `ModeTests.swift`.
- App: create `Theme/Theme.swift`, `Theme/MenuBarIcon.swift`, `App/AppModel.swift`, `App/AppDelegate.swift`, `App/WindowManager.swift`, `MenuBar/MenuPanel.swift`, `MenuBar/ModeRow.swift`, `Hotkeys/HotkeyRegistrar.swift`, `Debug/PreviewSystem.swift`, `Debug/SnapshotRenderer.swift`; modify `App/SwitchboardApp.swift`.

**Interfaces — Consumes:** everything in Tasks 3–6 (`ModeStore`, `WallpaperLibrary`, `HomeSnapshotter`, `SwitchEngine`, ports, live adapters `LiveDock()`, `LiveWorkspace()`, `LiveWallpaper()`, `LiveAppearance()`, `AppPaths.root/.wallpapers`).

**Interfaces — Produces:**
```swift
// Core
extension Mode {   // new stored property, also a new init parameter `symbol: String? = nil` (placed after `name`)
  public var symbol: String?                       // SF Symbol name; nil = default
  public var displaySymbol: String { get }         // symbol ?? (isHome ? "house.fill" : "circle.grid.2x2.fill")
}
extension ModeLibrary {
  public mutating func add(_ mode: Mode)
  public mutating func update(_ mode: Mode)        // replace by id; unknown id = no-op; isHome can never change
  @discardableResult public mutating func remove(_ id: UUID) -> Bool   // false for Home/unknown; removing active → activeModeID = home.id
  public var referencedWallpapers: Set<URL> { get }
}
// App
@Observable @MainActor final class AppModel {
  private(set) var library: ModeLibrary
  private(set) var switchingTo: UUID?              // non-nil while a switch runs
  private(set) var lastReport: SwitchReport?
  private(set) var storeWarning: String?
  private(set) var needsOnboarding: Bool           // !UserDefaults.standard.bool(forKey: "hasCompletedOnboarding")
  var onModeSwitched: ((Mode) -> Void)?            // Tasks 9/10 hook in here
  init(store:, wallpapers:, dock:, workspace:, wallpaper:, appearance:, registersHotkeys: Bool = true)  // all defaulted to live values
  func switchTo(_ id: UUID) async
  @discardableResult func addMode(name: String, symbol: String?) -> UUID
  func deleteMode(_ id: UUID) async                // Home refused; active → switch to Home first, then remove
  func update(_ mode: Mode)                        // library.update, save, prune wallpapers, re-sync hotkeys
  func setWallpaper(_ source: URL?, for id: UUID) throws   // nil clears; else WallpaperLibrary.importImage
  func completeOnboarding()
  func resolvedAppURL(_ bundleID: String) -> URL?  // NSWorkspace lookup, for icons / "Not found"
}
@Observable @MainActor final class WindowManager {
  init(model: AppModel)
  func showEditor(selecting id: UUID? = nil)
  func showOnboarding()
}
enum HotkeyRegistrar {
  static func name(for id: UUID) -> KeyboardShortcuts.Name        // "mode-<uuid>"
  static func sync(_ modes: [Mode], onTrigger: @escaping @MainActor (UUID) -> Void)
  static func display(_ hotkey: Hotkey) -> String                  // e.g. "⌃⌥1"
}
enum SnapshotRenderer { static func register(_ name: String, size: CGSize, _ view: @escaping @MainActor (AppModel) -> AnyView) }
```

- [ ] **Core TDD first.** Tests: `displaySymbolDefaults` (Home → `house.fill`, custom → `circle.grid.2x2.fill`, explicit symbol wins); `roundTripsLibrary` still passes with a symbol set in `sampleLibrary()`; `addAppends`; `updateReplacesByID`; `updateKeepsHomeFlag` (passing a copy with `isHome` flipped does not change it); `removeRefusesHome`; `removeActiveFallsBackToHome`; `referencedWallpapersCollectsNonNil`. RED → implement → GREEN.
- [ ] **Bootstrap** (in `AppModel.init`): `store.load()`; `nil` → `HomeSnapshotter.makeHome(...)`, library with Home active, save; `ModeStoreError.unreadable` (or any load error) → same, and `storeWarning = "Your saved modes couldn't be read, so Switchboard started fresh. The old file is kept in Application Support › Switchboard."`. Then `HotkeyRegistrar.sync` (if `registersHotkeys`). Exempt bundle IDs for the engine: `com.apple.finder` and `Bundle.main.bundleIdentifier`.
- [ ] **`switchTo`**: sets `switchingTo`, awaits `engine.switchTo`, on non-superseded result sets `library.activeModeID`, saves, stores `lastReport`, calls `onModeSwitched`, clears `switchingTo` — all state changes animated by the views, not the model.
- [ ] **App structure:** `SwitchboardApp` = `@NSApplicationDelegateAdaptor(AppDelegate.self)` + one `MenuBarExtra { MenuPanel() } label: { Image(nsImage: MenuBarIcon.image) }` with `.menuBarExtraStyle(.window)`, environment `appDelegate.model` and `appDelegate.windows`. `AppDelegate.applicationDidFinishLaunching`: run `SnapshotRenderer` if `--render-snapshots <dir>` is present (DEBUG only; renders, then `exit(0)`); else if `model.needsOnboarding` → `windows.showOnboarding()` (Task 12 supplies the view; until then show a placeholder `Text("Welcome")`).
- [ ] **WindowManager:** AppKit `NSWindow` + `NSHostingController`, one instance per window kind (reused if open, brought to front), `NSApp.activate()`. Editor: titled/closable/miniaturizable/resizable, min 760×520, title "Switchboard", `toolbarStyle = .unified` (Task 8 supplies `EditorView`; placeholder until then). Onboarding: 560×460 fixed, `titlebarAppearsTransparent`, `.fullSizeContentView`, title hidden, not resizable, centred.
- [ ] **MenuPanel** (width 300, padding 12):
  - Header: active mode's `displaySymbol` in a 28 pt accent-tinted circle, caption "Switchboard" (secondary), active mode name (title3, semibold).
  - Mode list (`ModeRow`, height 34, radius 8): symbol (accent when active, secondary otherwise), name, right side hotkey text (secondary, `HotkeyRegistrar.display`) or a small `ProgressView` while `switchingTo == id`. Active row background `Color.accentColor.opacity(0.14)` that **slides** between rows via `matchedGeometryEffect` (animation `Theme.Motion.emphasized`); hover background `.primary.opacity(0.06)` (`Theme.Motion.quick`). Click → `Task { await model.switchTo(id) }`. VoiceOver label "<name> mode", trait selected for active.
  - Status line (fades in/out, `.standard`): `storeWarning`, or from `lastReport`: "N app(s) not found" / first failed step text, with `exclamationmark.triangle` in secondary.
  - Footer after a divider, menu-like rows with hover: "Edit Modes…" (⌘,) → `windows.showEditor()`, "Welcome Tour" → `windows.showOnboarding()`, "Quit Switchboard" (⌘Q).
- [ ] **Hotkeys:** `sync` sets each mode's shortcut from `Mode.hotkey` (JSON is the source of truth), replaces its `onKeyUp` handler, and resets names of modes no longer present (track registered IDs in a static set).
- [ ] **Snapshot harness:** `PreviewSystem` = in-memory implementation of the four ports with sample data (Home + "Work" with hotkey ⌃⌥1, Home active); `AppModel.preview()` builds a model on it with a temp store dir and `registersHotkeys: false`. `SnapshotRenderer.renderAll(to:)` renders every registered view with `ImageRenderer` at scale 2 in light and dark (`NSAppearance(named:).performAsCurrentDrawingAppearance` + `.environment(\.colorScheme, …)`, opaque `windowBackgroundColor` background) to `<dir>/<name>-light.png` / `-dark.png`. Register `menu-panel` (300×auto, use 300×360).
- [ ] Verify: core tests PASS; app builds; snapshots of `menu-panel` look right in both modes; launching the app shows the template icon in the menu bar and the panel opens (you cannot click it — verifying via snapshots is enough). Commit `feat: menu bar panel, app model, hotkeys and theme`.

### Task 8: Editor window

**Files:** create `Editor/EditorView.swift`, `Editor/ModeDetailView.swift`, `Editor/AppListSection.swift`, `Editor/WallpaperField.swift`, `Editor/SymbolPicker.swift`, `Editor/StrictnessPicker.swift`; modify `App/WindowManager.swift` (use `EditorView`), `Debug/SnapshotRenderer.swift` (register views).

**Interfaces — Consumes:** `AppModel` (`library`, `update`, `addMode`, `deleteMode`, `setWallpaper`, `resolvedAppURL`), `HotkeyRegistrar.name(for:)`, `Theme`. **Produces:** `SymbolPicker(selection: Binding<String?>)` (reused by Task 12).

- [ ] `NavigationSplitView`: sidebar = modes (symbol + name; Home first), `+` button (adds "New Mode", selects it, list insertion animated with `.standard`), selection persists; detail = `ModeDetailView` for the selection, or a centred secondary "Select a mode" empty state.
- [ ] Detail (grouped `Form`, sections in this order):
  - **Mode:** Name `TextField`; Symbol button showing the current symbol that opens a popover `SymbolPicker` (8-column grid of `Theme.modeSymbols`, 32 pt cells, selected cell has an accent ring, selection change animated `.quick`).
  - **Dock apps:** rows in mode order — app icon (`NSWorkspace.shared.icon(forFile:)`, 20 pt), name, "Not found" capsule (secondary) when `resolvedAppURL` is nil, `Toggle("Open on switch")` (`.switch`, `.mini`), remove button (`minus.circle.fill`, labelled "Remove <name>"). Drag to reorder (`.onMove`) must work. "Add App…" → `NSOpenPanel` (`allowedContentTypes: [.application]`, directory `/Applications`, multiple selection), bundle ID via `Bundle(url:)`, duplicates ignored. Row insert/remove animated.
  - **Look:** Wallpaper — 96×60 thumbnail (radius 6, `.separatorColor` hairline) + "Choose…" (`NSOpenPanel`, `.image`) → `setWallpaper`, "Clear" when set; caption when nil: Home → "Choose a wallpaper for Home.", others → "No wallpaper — switching here leaves the wallpaper as it is."; "File missing" when the file is gone. Appearance — segmented `Picker` Light (`sun.max`) / Dark (`moon`).
  - **Hotkey:** `KeyboardShortcuts.Recorder(for: HotkeyRegistrar.name(for: mode.id))` with `onChange` → `mode.hotkey = Hotkey(carbonKeyCode:carbonModifiers:)` (or nil) → `update`.
  - **Strictness** (custom modes only; Home shows the caption "Home never restricts apps."): `StrictnessPicker` — radio list, each option title + one-line description, exactly:
    - Just hide — "Other apps are hidden. Bring them back any time."
    - Hide + gentle guard — "Hidden, and a small banner appears if one comes to the front."
    - Quit — "Other apps are asked to quit when you switch."
    - Strict block — "Other apps quit, and quit again if opened, until you switch modes."
  - **Delete** (custom modes only): destructive button → confirmation dialog title "Delete “<name>”?", message "This can't be undone.", buttons Delete (destructive) / Cancel → `deleteMode`.
- [ ] Every edit calls `model.update` immediately (edits apply on the next switch to that mode).
- [ ] Register snapshots `editor-home` and `editor-custom` (900×640, `KeyboardShortcuts.Recorder` may render blank in snapshots — acceptable). Verify, build, commit `feat: mode editor window`.

### Task 9: Autosave

**Files:** core `Autosave/AutosaveReconciler.swift`, test `AutosaveReconcilerTests.swift`; app `System/SystemObserver.swift`; modify `App/AppModel.swift`.

**Interfaces — Produces:**
```swift
public enum AutosaveReconciler {
  /// `baseline` = system state read after Switchboard's last switch settled (or the last accepted change).
  /// Returns the updated mode, or nil when `observed` matches `baseline` (nothing the user did).
  public static func reconcile(mode: Mode, baseline: SystemSnapshot, observed: SystemSnapshot,
                               appName: (String) -> String) -> Mode?
}
@MainActor final class SystemObserver {
  init(dock: DockControlling, wallpaper: WallpaperControlling, appearance: AppearanceControlling,
       onUserChange: @escaping @MainActor (_ baseline: SystemSnapshot, _ observed: SystemSnapshot) -> Void)
  func start()                                   // baseline = snapshot(); begin watching
  func suspend()                                 // a switch is starting: ignore everything
  func resume(settle: Duration = .seconds(3))    // after the settle period: baseline = snapshot(), watch again
  func snapshot() -> SystemSnapshot
}
```

- [ ] Rules: only fields that differ between `baseline` and `observed` are written. Dock order changed → `apps` follows `observed.dockBundleIDs`; kept apps keep `openOnSwitch` and name; newly pinned apps get `openOnSwitch = false` and `appName(id)`; unpinned apps are removed. Wallpaper/appearance changed → copied into the mode.
- [ ] Tests: `noChangeReturnsNil`; `pinAddsAppWithOpenOnSwitchOff`; `unpinRemovesApp`; `reorderKeepsToggles`; `wallpaperChangeIsSaved`; `appearanceChangeIsSaved`; `stateMatchingBaselineIsIgnored` (mode differs from system, system unchanged since baseline → nil); `onlyChangedFieldsAreWritten` (user changed appearance only → mode's apps untouched even though they differ from the Dock).
- [ ] `SystemObserver`: Dock polled every 2 s, wallpaper every 5 s, appearance via `DistributedNotificationCenter` `AppleInterfaceThemeChangedNotification` (plus the poll). After `onUserChange`, baseline = observed.
- [ ] `AppModel`: owns an observer (started after bootstrap); `switchTo` calls `suspend()` before and `resume()` after the engine; the user-change handler runs the reconciler on the active mode, imports a changed wallpaper with `WallpaperLibrary.importImage` (skip the wallpaper change if the import fails), then `update`. Review Focus 3: no autosave while a switch runs or settles.
- [ ] Verify: tests PASS, app builds; commit `feat: autosave Dock, wallpaper and appearance changes`.

### Task 10: Strictness guard and banner

**Files:** core `Strictness/StrictnessPolicy.swift`, test `StrictnessPolicyTests.swift`; app `Guard/StrictnessGuard.swift`, `Guard/GuardBannerPanel.swift`, `Guard/GuardBannerView.swift`; modify `App/AppModel.swift` (own and start the guard), `Debug/SnapshotRenderer.swift`.

**Interfaces — Produces:**
```swift
public enum GuardEvent: Sendable { case launched, activated }
public enum GuardAction: Equatable, Sendable { case none, showBanner, quit }
public enum StrictnessPolicy {
  public static let requitInterval: TimeInterval = 10
  public static func action(for event: GuardEvent, app: RunningApp, mode: Mode, exempt: Set<String>,
                            allowedThisSession: Set<String>, lastQuitAt: Date?, now: Date) -> GuardAction
}
```

- [ ] Rules: `.none` if Home, `bundleID` nil, exempt, not regular, in the mode, or session-allowed. `.justHide` / `.quit` → `.none`. `.gentleGuard` → `.activated` gives `.showBanner`, `.launched` gives `.none`. `.strictBlock` → `.quit` for both events, unless `lastQuitAt` is less than `requitInterval` before `now` → `.none` (Review Focus 4).
- [ ] Tests: one per rule above plus `quitIsThrottledFor10Seconds` and `quitAllowedAgainAfter10Seconds`.
- [ ] `StrictnessGuard` observes `NSWorkspace.didLaunchApplicationNotification` / `didActivateApplicationNotification`, applies the policy to the active mode, quits via `WorkspaceControlling.quit` (recording `lastQuitAt` per bundle ID), and clears `allowedThisSession` and `lastQuitAt` whenever `AppModel.onModeSwitched` fires.
- [ ] Banner: one at a time (a new one replaces the old). `GuardBannerPanel` = `NSPanel` (`.nonactivatingPanel`, `.borderless`, level `.statusBar`, clear background, `hasShadow = false`, `collectionBehavior [.canJoinAllSpaces, .fullScreenAuxiliary]`), 420×88, top-centre of the screen with the mouse, 12 pt below the menu bar. `GuardBannerView`: glass card (`.glassEffect(.regular, in: .rect(cornerRadius: 18))`), app icon 32 pt, headline exactly `"<App> isn't in <Mode> mode"`, buttons **Hide again** (`.borderedProminent`, hides the app) and **Allow this session** (`.bordered`, adds the bundle ID to the allowed set). Enters by sliding down 12 pt + fading in (`.emphasized`), leaves by sliding up + fading out (`.quick`), auto-dismisses after 8 s; reduce motion → fade only.
- [ ] Register snapshot `guard-banner` (420×88). Verify, build, commit `feat: strictness guard and banner`. (No manual run on this Mac — see shared rules.)

### Task 12: Onboarding tour

**Files:** create `Onboarding/OnboardingView.swift`, `Onboarding/OnboardingStep.swift`, `Onboarding/MenuBarHint.swift`; modify `App/WindowManager.swift` (use `OnboardingView`), `Debug/SnapshotRenderer.swift`.

**Interfaces — Consumes:** `AppModel` (`library.home`, `addMode`, `completeOnboarding`, `resolvedAppURL`), `WindowManager.showEditor`, `SymbolPicker`, `MenuBarIcon.image`, `LiveAppearance`, `Theme`.

- [ ] Five steps in a 560×460 window, page dots at the bottom (accent for current; dot change animated `.quick`), Back (hidden on step 1) and a default primary button (Return). Content changes slide horizontally in the direction of travel with fade (`.asymmetric` move + opacity, `.standard`); reduce motion → crossfade. Copy exactly:
  1. **Welcome** — app icon (`NSApp.applicationIconImage`, 96 pt, scales in from 0.9 with `.emphasized` on appear), title "Welcome to Switchboard", body "Switch your whole Mac between modes — Dock, open apps, wallpaper and light or dark — in one click." Button "Get Started".
  2. **Meet Home** — title "This is Home", body "We saved your current setup as Home. You can always switch back to it." Shows up to 12 of Home's Dock app icons (36 pt) in a row that fade/rise in one after another (0.04 s stagger), then an appearance chip ("Light"/"Dark" with symbol) and the wallpaper thumbnail if Home has one, else the caption "No wallpaper saved — choose one in the editor." Button "Continue".
  3. **Light and dark** — title "Light and dark", body "Switchboard switches appearance through System Events. macOS asks for permission once." Button "Allow Access" runs `tell application "System Events" to tell appearance preferences to get dark mode` via `NSAppleScript`; success → accent `checkmark.circle.fill` + "Allowed"; failure → "Not allowed. You can change this later in System Settings › Privacy & Security › Automation." Primary button "Continue" (allowed either way).
  4. **Your first mode** — title "Make your first mode", body "Give it a name and a symbol. You'll add apps and a hotkey in the editor." Name field (placeholder "Work") + inline `SymbolPicker`. Primary "Create Mode" (disabled while the name is blank) → `addMode`, then advance; secondary "Skip for now".
  5. **All set** — `MenuBarHint`: a faux menu-bar strip (rounded, `.bar` material) with the template icon highlighted and a small arrow pointing to it, gently nudging up 3 pt twice on appear (not looping). Title "You're all set", body "Switchboard lives in your menu bar. Click it to switch modes, or press a mode's hotkey." Buttons "Open Editor" (secondary → `completeOnboarding`, close, `showEditor` selecting the created mode if any) and "Done" (primary → `completeOnboarding`, close).
- [ ] Closing the window early also counts as completed (don't nag on every launch). "Welcome Tour" from the menu always shows it again from step 1.
- [ ] Register snapshots `onboarding-1` … `onboarding-5` (560×460). Verify, build, commit `feat: onboarding tour`.

### Task 11: Polish, README, final pass

- [ ] Re-render every snapshot in light and dark; fix inconsistencies in spacing, radii, colour and copy against the design system.
- [ ] README: what it does (short), a screenshot of the menu panel and editor (from the snapshots, saved under `docs/images/`), build steps, permissions (Automation), Dock backups and how to restore one (`defaults import com.apple.dock <backup>; killall Dock`), known limits (dynamic wallpapers may not round-trip; Debug builds are ad-hoc signed without hardened runtime).
- [ ] Core tests PASS, app builds clean; commit `docs: README and polish` and push.
