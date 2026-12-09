import Foundation

/// One entry of `com.apple.dock` `persistent-apps`, as CFPreferences returns it.
public typealias DockEntry = [String: Any]

/// Reading and building Dock app tiles (shape: docs/notes/macos26-findings.md).
public enum DockTile {
    /// The app's bundle ID; nil for spacers and anything that is not an app tile.
    public static func bundleID(of entry: DockEntry) -> String? {
        guard entry["tile-type"] as? String == "file-tile",
              let tileData = entry["tile-data"] as? [String: Any] else { return nil }
        return tileData["bundle-identifier"] as? String
    }

    /// A minimal app tile; the Dock fills in GUID, bookmark and dates itself.
    public static func make(bundleID: String, appURL: URL, label: String) -> DockEntry {
        var urlString = URL(fileURLWithPath: appURL.path, isDirectory: true).absoluteString
        if !urlString.hasSuffix("/") { urlString += "/" }
        return [
            "tile-type": "file-tile",
            "tile-data": [
                "bundle-identifier": bundleID,
                "file-data": ["_CFURLString": urlString, "_CFURLStringType": 15],
                "file-label": label,
                "file-type": 41,
            ] as [String: Any],
        ]
    }
}
