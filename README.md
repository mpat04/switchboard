# Switchboard

A native macOS menu bar app that switches your Mac between workspace modes. A mode sets the Dock apps, which apps stay open, the wallpaper, and light or dark appearance.

Requires macOS 26 Tahoe. Not sandboxed; not distributed on the Mac App Store.

![Menu panel](docs/images/menu-panel-light.png)

## What it does

- Click a mode in the menu bar panel (or press its hotkey) to switch the whole Mac at once.
- **Home** is made on first launch from your current setup. It can't be deleted and never hides or quits anything.
- Each mode has a strictness for apps that aren't in it:
  - **Just hide**: they're hidden, and you can bring them back any time.
  - **Hide + gentle guard** (the default for new modes): they're hidden, and if one comes to the front a small banner offers **Hide again** or **Allow this session**.
  - **Quit**: they're asked to quit when you switch.
  - **Strict block**: they quit when you switch, and quit again if opened, until you switch modes.
- Changes you make to the Dock, wallpaper or appearance while a mode is active are saved back into that mode.
- Changing the active mode's light or dark setting in the editor applies it right away.
- Setting light or dark turns off macOS's Auto appearance. Turn it back on in System Settings > Appearance if you want it.
- Finder and Switchboard itself are never hidden or quit. Apps are quit with a normal quit request, so save prompts still appear.

![Mode editor](docs/images/editor-custom-light.png)

![Guard banner](docs/images/guard-banner-light.png)

![Welcome tour](docs/images/onboarding-1-light.png)

## Download

1. Download `Switchboard-<version>.zip` from the [latest release](https://github.com/mpat04/switchboard/releases/latest).
2. Optional: check that the file wasn't altered on the way. In Terminal, in the folder with the download, run
   `shasum -a 256 Switchboard-<version>.zip` and compare the result with the checksum in the release notes. They must match exactly.
3. Unzip it and drag **Switchboard** into your **Applications** folder.
4. Open it. The first time, macOS says it can't verify the developer, because Switchboard isn't notarized by Apple (that needs a paid Apple Developer account). Click **Done**, then go to **System Settings › Privacy & Security**, scroll down, and click **Open Anyway** next to Switchboard. You only do this once.

Every release is built from the tagged source in this repository, so you can also read the code or build it yourself (below). To start Switchboard when you log in, add it in **System Settings › General › Login Items**.

## Build

You need Xcode 27 and macOS 26.

```sh
xcodebuild -project Switchboard.xcodeproj -scheme Switchboard -configuration Debug -derivedDataPath build build
open build/Build/Products/Debug/Switchboard.app
```

Core logic has its own tests:

```sh
swift test --package-path Packages/SwitchboardCore
```

## Permissions

Switching between light and dark goes through System Events, so macOS asks once for **Automation** access. If you said no, turn it on under System Settings > Privacy & Security > Automation > Switchboard > System Events. Everything else works without it.

## Dock backups

Before every change to the Dock, Switchboard copies your Dock preferences to:

```
~/Library/Application Support/Switchboard/DockBackups/com.apple.dock-<timestamp>.plist
```

The newest 20 are kept. Only the app tiles (`persistent-apps`) are rewritten; folders, stacks and the Trash are left alone. To restore one, list the backups (newest last), then import the one you want, replacing `<timestamp>` with its timestamp. Backups made in the same second get a `_2`, `_3`, … suffix before `.plist`; include it.

```sh
ls ~/Library/Application\ Support/Switchboard/DockBackups/
defaults import com.apple.dock ~/Library/Application\ Support/Switchboard/DockBackups/com.apple.dock-<timestamp>.plist
killall -KILL Dock
```

Use `-KILL`: a Dock that quits normally can save its old app list over the one you just imported.

## Where things live

Everything is under `~/Library/Application Support/Switchboard/`: `modes.json`, `Wallpapers/` (a copy of each wallpaper a mode uses) and `DockBackups/`.

If `modes.json` can't be read, Switchboard moves it aside as `modes.corrupt-<timestamp>.json`, starts fresh with a new Home, and keeps the wallpaper copies the old file uses. To go back to it, quit Switchboard, rename that file to `modes.json` (replacing the new one), and open Switchboard again.

## Known limits

- Dynamic and aerial wallpapers may not round-trip; a mode may come back with a still image.
- Debug builds are ad-hoc signed without the hardened runtime. Release signing is not set up yet.
- Out of scope for v1: Focus, window layouts, Spaces, widgets, launch at login.

See `2026-12-09-switchboard-spec.md` for the full spec.

## License

MIT. See [LICENSE](LICENSE).
