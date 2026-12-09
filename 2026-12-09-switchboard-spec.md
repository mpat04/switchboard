# Switchboard — Product Spec (v1)

Native macOS **menu bar app** that switches the Mac between user-defined workspace modes.
Goal: a tool I use every day that also works as a portfolio piece.

## Platform & project
- Swift + SwiftUI, Xcode project (use `MenuBarExtra` for the menu bar UI)
- Minimum target: **macOS 26 Tahoe** (personal use)
- **Not sandboxed** (required to rewrite the Dock's preferences). Not for the Mac App Store.
- Private GitHub repo
- Timeline: v1 built over one weekend

## Modes
- **Home**: created automatically on first launch by snapshotting the current Dock apps and their order, wallpaper and light/dark appearance. Home never restricts apps.
- **Custom modes**: the user can create as many as they want.

Each mode stores:
- name
- apps: bundle ID, Dock position, `openOnSwitch` toggle
- wallpaper (image file URL)
- appearance (light / dark)
- hotkey (user-recorded)
- strictness level (see below)
- (v2) Focus name

Persist as JSON in `~/Library/Application Support/Switchboard/`.

## Switching
- Trigger: the menu bar icon lists the modes, or the user presses a per-mode hotkey recorded in the editor (consider the `KeyboardShortcuts` Swift package by sindresorhus).
- On switch:
  1. Replace the Dock's apps with the mode's apps, in the mode's order. **Keep Home's folders/stacks (e.g. Downloads) in every mode**; Trash always stays. (Rewrite `com.apple.dock` `persistent-apps`, then restart the Dock. A brief Dock flicker is acceptable.)
  2. Apply the mode's strictness to apps outside the mode (default: hide, not quit).
  3. Launch the mode's apps that have `openOnSwitch = true`.
  4. Set the wallpaper on all screens.
  5. Set light/dark appearance (via Apple Events to System Events; needs a one-time Automation permission).

## Strictness (set per mode)
| Level | Behavior for apps not in the mode |
|---|---|
| Just hide | Hidden; free to bring back |
| **Hide + gentle guard** (default for new modes) | Hidden; if one comes to the front, show a small banner: "<App> isn't in <Mode> mode" with **Hide again** / **Allow this session** |
| Quit | Asked to quit (normal macOS save prompts still appear) |
| Strict block | Quit on switch, and quit again whenever opened until the mode changes |

Home = no restrictions. Detect launches and activations with `NSWorkspace` notifications.

## Autosave
While a mode is active, user changes to the **Dock (pin, unpin, reorder), wallpaper, or light/dark** are saved into that mode automatically. Changes Switchboard makes itself during a switch must be ignored, so they don't overwrite the mode.

## Editor (settings window)
- Create, rename and delete modes (Home can't be deleted)
- Add or remove apps (app picker), drag to reorder the Dock, set the `openOnSwitch` toggle
- Pick wallpaper, appearance, hotkey and strictness

## Out of scope
- v2: Focus per mode, via a helper Shortcut using the Shortcuts "Set Focus" action, run with `shortcuts run`. macOS has no public API for setting Focus directly.
- Not planned: window layouts, Spaces/desktops, per-mode widgets (no macOS API), App Store distribution.

## Known risks to check early
- Dock plist format and restart behavior on macOS 26
- Wallpaper read/write for dynamic or system wallpapers (may not round-trip; static images are fine)
- Telling user changes apart from Switchboard's own changes for autosave

## Build plan
**Day 1, engine:** project setup → data model + JSON storage → Home snapshot → switch engine (Dock, hide, launch, wallpaper, theme)
**Day 2, experience:** menu bar + hotkeys → editor window → autosave watcher → strictness guard → testing, polish, README

## How to work with me
- Outline your plan and wait for my approval before writing code; after each major step, summarize what you did and what's next.
- Show me before deleting, overwriting or renaming existing files. Stay inside the project folder.
- Before writing anything to my real Dock preferences, back up `com.apple.dock.plist`.
