import Foundation

public enum AutosaveReconciler {
    /// `baseline` = system state read after Switchboard's last switch settled (or the last accepted change).
    /// Returns the updated mode, or nil when `observed` matches `baseline` (nothing the user did).
    public static func reconcile(mode: Mode, baseline: SystemSnapshot, observed: SystemSnapshot,
                                 appName: (String) -> String) -> Mode? {
        guard observed != baseline else { return nil }
        var updated = mode

        if observed.dockBundleIDs != baseline.dockBundleIDs {
            let existing = Dictionary(mode.apps.map { ($0.bundleID, $0) }, uniquingKeysWith: { first, _ in first })
            updated.apps = observed.dockBundleIDs.map { id in
                existing[id] ?? ModeApp(bundleID: id, name: appName(id), openOnSwitch: false)
            }
        }
        if observed.wallpaperURL != baseline.wallpaperURL {
            updated.wallpaperURL = observed.wallpaperURL
        }
        if observed.appearance != baseline.appearance {
            updated.appearance = observed.appearance
        }
        return updated == mode ? nil : updated
    }
}
