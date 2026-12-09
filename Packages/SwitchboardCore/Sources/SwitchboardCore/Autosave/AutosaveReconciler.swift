import Foundation

public enum AutosaveReconciler {
    /// `baseline` = system state read after Switchboard's last switch settled (or the last accepted change).
    /// Returns the updated mode, or nil when `observed` matches `baseline` (nothing the user did).
    ///
    /// Reads that look like a glitch are ignored rather than saved: no wallpaper (display reconfiguration,
    /// non-image providers) when there was one, and a Dock with no apps when it had some.
    public static func reconcile(mode: Mode, baseline: SystemSnapshot, observed: SystemSnapshot,
                                 appName: (String) -> String) -> Mode? {
        guard observed != baseline else { return nil }
        var updated = mode

        let dockReadFailed = observed.dockBundleIDs.isEmpty && !baseline.dockBundleIDs.isEmpty
        if observed.dockBundleIDs != baseline.dockBundleIDs, !dockReadFailed {
            updated.apps = mergedApps(mode: mode.apps, baseline: baseline.dockBundleIDs,
                                      observed: observed.dockBundleIDs, appName: appName)
        }
        let wallpaperReadFailed = observed.wallpaperURL == nil && baseline.wallpaperURL != nil
        if observed.wallpaperURL != baseline.wallpaperURL, !wallpaperReadFailed {
            updated.wallpaperURL = observed.wallpaperURL
        }
        if observed.appearance != baseline.appearance {
            updated.appearance = observed.appearance
        }
        return updated == mode ? nil : updated
    }

    /// The observed Dock order, with each existing app's settings kept. An app is dropped only if it was
    /// in the baseline Dock and is gone now; mode apps the Dock never showed (not installed) stay,
    /// placed after the mode app they followed before.
    private static func mergedApps(mode: [ModeApp], baseline: [String], observed: [String],
                                   appName: (String) -> String) -> [ModeApp] {
        let existing = Dictionary(mode.map { ($0.bundleID, $0) }, uniquingKeysWith: { first, _ in first })
        var result = observed.map { id in
            existing[id] ?? ModeApp(bundleID: id, name: appName(id), openOnSwitch: false)
        }
        let inBaseline = Set(baseline)
        var insertAt = 0
        for app in mode {
            if let index = result.firstIndex(where: { $0.bundleID == app.bundleID }) {
                insertAt = index + 1
            } else if !inBaseline.contains(app.bundleID) {
                result.insert(app, at: insertAt)
                insertAt += 1
            }
        }
        return result
    }
}
