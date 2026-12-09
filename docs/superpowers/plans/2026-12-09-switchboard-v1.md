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

### Task 7: AppModel, menu bar, hotkeys

**Files:** `App/AppModel.swift`, `MenuBar/MenuBarContent.swift`, `Hotkeys/HotkeyRegistrar.swift`; modify `App/SwitchboardApp.swift`.

**Interfaces — Produces:**
```swift
@Observable @MainActor final class AppModel {
  var library: ModeLibrary; var lastReport: SwitchReport?; var storeWarning: String?
  func switchTo(_ id: UUID) async
  func addMode() -> UUID; func deleteMode(_ id: UUID)          // Home refused; active → switch to Home
  func update(_ mode: Mode)                                      // saves; re-syncs hotkeys
}
enum HotkeyRegistrar { static func sync(_ modes: [Mode], onTrigger: @escaping (UUID) -> Void) }
```

- [ ] Launch: `ModeStore.load()`; nil → `HomeSnapshotter.makeHome`, save, active = Home; `.unreadable` → same, plus `storeWarning` shown as a disabled menu line.
- [ ] Menu: one item per mode (checkmark on active, hotkey shown), divider, "Edit Modes…" (opens editor window via `openWindow(id: "editor")` + `NSApp.activate()`), "Quit Switchboard".
- [ ] Hotkeys: `KeyboardShortcuts.Name("mode-\(id.uuidString)")`, set from `Mode.hotkey` (JSON is the source of truth), `onKeyUp` → `switchTo`. Names for deleted modes are reset.
- [ ] Verify (manual): menu lists Home on a fresh App Support dir; switching from the menu and a hotkey both work; commit `feat: menu bar and per-mode hotkeys`.

### Task 8: Editor window

**Files:** `Editor/EditorView.swift`, `Editor/ModeDetailView.swift`, `Editor/AppListSection.swift`, `Editor/WallpaperField.swift`; modify `SwitchboardApp.swift` (add `Window("Switchboard", id: "editor")`).

- [ ] `NavigationSplitView`: sidebar = modes (+ / − buttons; − disabled for Home; delete asks for confirmation); detail = form with Name, Apps, Wallpaper, Appearance, Hotkey, Strictness (strictness picker hidden for Home with the note "Home never restricts apps").
- [ ] Apps: `List` with `.onMove` (Dock order), `Toggle` for Open on switch, remove button, "Add App…" via `NSOpenPanel` (`allowedContentTypes: [.application]`, starting in `/Applications`) reading the bundle ID from `Bundle(url:)`; apps not resolvable via `NSWorkspace.urlForApplication(withBundleIdentifier:)` show "Not found".
- [ ] Wallpaper: thumbnail + "Choose…" (`NSOpenPanel`, `.image`) → `WallpaperLibrary.importImage`; no wallpaper shows "No wallpaper — switching here leaves the wallpaper as it is" (Home: "Choose a wallpaper for Home"); missing file shows "File missing".
- [ ] Hotkey: `KeyboardShortcuts.Recorder` → `AppModel.update` stores `Hotkey(carbonKeyCode:carbonModifiers:)`.
- [ ] Edits are saved immediately; they apply to the Dock/system on the next switch to that mode.
- [ ] Verify (manual): create, rename, reorder, delete (including the active mode → lands in Home); relaunch shows the same data; commit `feat: mode editor window`.

### Task 9: Autosave

**Files:** core `Autosave/AutosaveReconciler.swift`, test `AutosaveReconcilerTests.swift`; app `System/SystemObserver.swift`; modify `AppModel`.

**Interfaces — Produces:**
```swift
public enum AutosaveReconciler {
  /// `baseline` = the system state read back after Switchboard's last switch settled (or the last accepted change).
  /// Returns the updated mode, or nil when `observed` matches `baseline` (nothing the user did).
  public static func reconcile(mode: Mode, baseline: SystemSnapshot, observed: SystemSnapshot) -> Mode?
}
```

- [ ] Rules: Dock order changed → `apps` follows `observed.dockBundleIDs`; kept apps keep `openOnSwitch`; newly pinned apps get `openOnSwitch = false` and a name; unpinned apps are removed. Wallpaper/appearance changed → copy into mode (the reconciler stores the observed URL; `AppModel` then replaces it with `WallpaperLibrary.importImage` before saving). Only fields that differ from `baseline` are written.
- [ ] `SystemObserver`: polls the Dock (2 s) and wallpaper (5 s); listens to `DistributedNotificationCenter` `AppleInterfaceThemeChangedNotification`. Ignores everything while `engine.isSwitching` and for a 3 s settle period afterwards; at the end of the settle period it reads the system into the new `baseline`.
- [ ] Tests: `noChangeReturnsNil`; `pinAddsAppWithOpenOnSwitchOff`; `unpinRemovesApp`; `reorderKeepsToggles`; `wallpaperChangeIsSaved`; `appearanceChangeIsSaved`; `stateMatchingBaselineIsIgnored` (Switchboard's own writes).
- [ ] Run → FAIL; implement; run → PASS. Manual: pin an app in the Dock while in a custom mode → appears in the editor; switch modes → neither mode is altered by the switch itself. Commit `feat: autosave Dock, wallpaper and appearance changes`.

### Task 10: Strictness guard

**Files:** core `Strictness/StrictnessPolicy.swift`, test `StrictnessPolicyTests.swift`; app `Guard/StrictnessGuard.swift`, `Guard/GuardBannerPanel.swift`, `Guard/GuardBannerView.swift`.

**Interfaces — Produces:**
```swift
public enum GuardEvent: Sendable { case launched, activated }
public enum GuardAction: Equatable, Sendable { case none, showBanner, quit }
public enum StrictnessPolicy {
  public static func action(for event: GuardEvent, app: RunningApp, mode: Mode,
                            exempt: Set<String>, allowedThisSession: Set<String>,
                            lastQuitAt: Date?, now: Date) -> GuardAction
}
```

- [ ] Rules: `.none` if Home, exempt, not regular, in mode, or session-allowed. `.justHide` / `.quit` → `.none`. `.gentleGuard` → `.activated` gives `.showBanner`, `.launched` gives `.none`. `.strictBlock` → `.quit`, unless `lastQuitAt` is under 10 s ago → `.none` (Review Focus 4).
- [ ] Tests: one per rule above, plus `quitIsThrottledFor10Seconds`.
- [ ] `StrictnessGuard` observes `NSWorkspace.didLaunchApplicationNotification` / `didActivateApplicationNotification`, applies the policy, and clears `allowedThisSession` on every mode switch. Banner: non-activating `NSPanel`, top-centre of the active screen, copy per Global Constraints; **Hide again** hides the app, **Allow this session** adds its bundle ID to the set; dismisses itself after 8 s.
- [ ] Verify: tests PASS; manual run of each level against TextEdit. Commit `feat: strictness guard and banner`.

### Task 11: Polish, README, final pass

- [ ] Menu bar icon reflects the active mode (SF Symbol + mode name tooltip); `lastReport` problems appear as a menu line ("2 apps not found").
- [ ] README: what it does, screenshots, build steps, permissions (Automation), how Dock backups work and how to restore one (`defaults import com.apple.dock <backup>; killall Dock`), known limits (dynamic wallpapers may not round-trip).
- [ ] Full manual checklist: first launch creates Home; each strictness level; hotkeys; autosave; two displays (if available); relaunch persists; restore a Dock backup.
- [ ] Core tests PASS, app build succeeds; commit `docs: README` and push.
