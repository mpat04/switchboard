# macOS 26 spike findings (Task 2, 2026-12-09)

Tested on macOS 26.7.3 (25G342) with `scripts/spike.swift`. Backup taken first (`backups/`, gitignored).

## Dock (`com.apple.dock`)

- Reading via `CFPreferencesAppSynchronize` + `CFPreferencesCopyAppValue` works from a non-sandboxed process.
- Every app entry in `persistent-apps` is `tile-type = "file-tile"`. Shape:
  ```
  GUID: Number
  tile-type: "file-tile"
  tile-data:
    bundle-identifier: String
    file-data: { _CFURLString: "file:///Applications/X.app/" (trailing slash), _CFURLStringType: 15 }
    file-label: String
    file-type: 41            (app)
    book: Data               (bookmark)
    dock-extra: false, is-beta: false
    file-mod-date / parent-mod-date: Number
  ```
- No spacers in the test Dock; spacer handling (`spacer-tile` / `small-spacer-tile`) stays as planned (dropped).
- `persistent-others` was empty on the test machine (no folders/stacks). It is still never written.
- Other keys Switchboard must not touch: `recent-apps`, `show-recents`, `mod-count`, `version`, layout/hot-corner keys.
- **Round trip:** writing the identical `persistent-apps` value + `CFPreferencesAppSynchronize` + `killall Dock` brings the Dock back unchanged; the exported domain afterwards equals the backup key-for-key (`mod-count` not bumped by the restart).
- **Not yet verified:** that the Dock accepts a newly synthesized tile without `GUID`, `book` and mod dates. Checked in Task 5's manual step (with a backup).

Impact on Task 4: synthesized tiles carry `tile-type`, `bundle-identifier`, `file-data` (type 15, trailing-slash file URL), `file-label`, and `file-type = 41`. Existing tiles are reused verbatim (keeps `GUID`/`book`).

## Wallpaper

- `NSWorkspace.desktopImageURL(for:)` returned a `file://` URL to a JPEG **whose file had since been deleted**. The system keeps showing a cached copy (the wallpaper store, `~/Library/Application Support/com.apple.wallpaper/Store/Index.plist`, lists provider `com.apple.wallpaper.choice.image`).
- So a snapshot can capture a wallpaper URL that cannot be re-applied. Setting a different wallpaper would lose the current one permanently.
- Setting wallpaper was not exercised (to avoid losing the user's current image).

## Appearance

- Read: global default `AppleInterfaceStyle` (`"Dark"` or absent = light); System Events `dark mode` agrees.
- Write: `tell application "System Events" to tell appearance preferences to set dark mode to <bool>` works both ways within ~1 s.
- `AppleInterfaceStyleSwitchesAutomatically` was unset (Auto off). Setting dark mode while Auto is on is untested.
- The Automation permission is per calling app: the test ran from an app already allowed, so Switchboard will get its own one-time prompt.
