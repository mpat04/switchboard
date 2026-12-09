import Foundation

/// Pure transform from a mode's app list to a new `persistent-apps` value.
public enum DockLayout {
    public static func appBundleIDs(in persistentApps: [DockEntry]) -> [String] {
        persistentApps.compactMap(DockTile.bundleID(of:))
    }

    /// Entries in mode order. An app already in the Dock keeps its entry verbatim; others get a new tile.
    /// Apps `resolve` cannot find are left out and reported in `missing`, even if the Dock still lists them.
    public static func persistentApps(for apps: [ModeApp], current: [DockEntry],
                                      resolve: (String) -> URL?) -> (entries: [DockEntry], missing: [String]) {
        var existing: [String: DockEntry] = [:]
        for entry in current {
            if let id = DockTile.bundleID(of: entry), existing[id] == nil { existing[id] = entry }
        }
        var entries: [DockEntry] = []
        var missing: [String] = []
        for app in apps {
            guard let url = resolve(app.bundleID) else {
                missing.append(app.bundleID)
                continue
            }
            entries.append(existing[app.bundleID]
                ?? DockTile.make(bundleID: app.bundleID, appURL: url, label: app.name))
        }
        return (entries, missing)
    }
}
