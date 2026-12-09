import Foundation
import Testing
@testable import SwitchboardCore

/// Synthetic tile in the shape recorded in docs/notes/macos26-findings.md (no real user data).
private func existingTile(_ bundleID: String, extra: String = "keep-me") -> DockEntry {
    [
        "GUID": 12345,
        "tile-type": "file-tile",
        "tile-data": [
            "bundle-identifier": bundleID,
            "book": Data([1, 2, 3]),
            "file-data": ["_CFURLString": "file:///Applications/\(bundleID).app/", "_CFURLStringType": 15],
            "file-label": bundleID,
            "file-type": 41,
            "x-unknown": extra,
        ] as [String: Any],
    ]
}

private func spacer() -> DockEntry { ["tile-type": "spacer-tile", "tile-data": [String: Any]()] }

private func app(_ id: String) -> ModeApp { ModeApp(bundleID: id, name: id, openOnSwitch: false) }

private func resolveAll(_ id: String) -> URL? { URL(fileURLWithPath: "/Applications/\(id).app") }

@Test func ordersEntriesByMode() {
    let current = [existingTile("a"), existingTile("b"), existingTile("c")]
    let result = DockLayout.persistentApps(for: [app("c"), app("a")], current: current, resolve: resolveAll)
    #expect(DockLayout.appBundleIDs(in: result.entries) == ["c", "a"])
    #expect(result.missing.isEmpty)
}

@Test func reusesExistingEntryVerbatim() {
    let current = [existingTile("a", extra: "original")]
    let result = DockLayout.persistentApps(for: [app("a")], current: current, resolve: resolveAll)
    let tileData = result.entries[0]["tile-data"] as? [String: Any]
    #expect(tileData?["x-unknown"] as? String == "original")
    #expect(result.entries[0]["GUID"] as? Int == 12345)
}

@Test func synthesizesTileForAppNotInDock() {
    let result = DockLayout.persistentApps(for: [app("com.example.New")], current: [],
                                           resolve: { _ in URL(fileURLWithPath: "/Applications/New App.app") })
    let entry = result.entries[0]
    let tileData = entry["tile-data"] as? [String: Any]
    let fileData = tileData?["file-data"] as? [String: Any]
    #expect(entry["tile-type"] as? String == "file-tile")
    #expect(tileData?["bundle-identifier"] as? String == "com.example.New")
    #expect(tileData?["file-label"] as? String == "com.example.New")
    #expect(tileData?["file-type"] as? Int == 41)
    #expect(fileData?["_CFURLStringType"] as? Int == 15)
    #expect(fileData?["_CFURLString"] as? String == "file:///Applications/New%20App.app/")
}

@Test func skipsAndReportsMissingApps() {
    // "gone" is still in the Dock but no longer installed: it must not be written back.
    let current = [existingTile("gone"), existingTile("a")]
    let result = DockLayout.persistentApps(for: [app("gone"), app("a"), app("never")], current: current,
                                           resolve: { $0 == "a" ? resolveAll($0) : nil })
    #expect(DockLayout.appBundleIDs(in: result.entries) == ["a"])
    #expect(result.missing == ["gone", "never"])
}

@Test func spacersAreDropped() {
    let current = [existingTile("a"), spacer(), existingTile("b")]
    let result = DockLayout.persistentApps(for: [app("a"), app("b")], current: current, resolve: resolveAll)
    #expect(result.entries.count == 2)
}

@Test func appBundleIDsIgnoresSpacers() {
    #expect(DockLayout.appBundleIDs(in: [existingTile("a"), spacer(), existingTile("b")]) == ["a", "b"])
}
