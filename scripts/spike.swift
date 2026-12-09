// Task 2 risk spike: how macOS 26 stores the Dock, wallpaper and appearance.
// Usage: swift scripts/spike.swift dump        (read-only)
//        swift scripts/spike.swift roundtrip   (backs up the Dock to backups/, then writes persistent-apps
//                                              back unchanged and restarts Dock; aborts if either step fails)
//        swift scripts/spike.swift wallpaper   (read-only)
import AppKit
import Foundation

let dock = "com.apple.dock" as CFString

func readArray(_ key: String) -> [[String: Any]] {
    CFPreferencesAppSynchronize(dock)
    return CFPreferencesCopyAppValue(key as CFString, dock) as? [[String: Any]] ?? []
}

/// nil when the key is missing or unreadable (never treated as an empty Dock).
func readArrayIfPresent(_ key: String) -> [[String: Any]]? {
    CFPreferencesAppSynchronize(dock)
    return CFPreferencesCopyAppValue(key as CFString, dock) as? [[String: Any]]
}

/// `defaults export com.apple.dock backups/com.apple.dock-<timestamp>.plist`; exits the script if it fails.
func backUpDockOrExit() -> URL {
    let backups = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("backups")
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = TimeZone(identifier: "UTC")
    formatter.dateFormat = "yyyyMMdd'T'HHmmss'Z'"
    let target = backups.appendingPathComponent("com.apple.dock-\(formatter.string(from: Date())).plist")
    do {
        try FileManager.default.createDirectory(at: backups, withIntermediateDirectories: true)
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/defaults")
        p.arguments = ["export", "com.apple.dock", target.path]
        try p.run(); p.waitUntilExit()
        guard p.terminationStatus == 0, FileManager.default.fileExists(atPath: target.path) else {
            print("abort: defaults export exited \(p.terminationStatus); nothing was written"); exit(1)
        }
    } catch {
        print("abort: couldn't back up the Dock (\(error)); nothing was written"); exit(1)
    }
    return target
}

func shape(_ value: Any, indent: String = "") -> String {
    switch value {
    case let d as [String: Any]:
        return d.keys.sorted().map { k in
            let v = d[k]!
            if v is [String: Any] { return "\(indent)\(k): {\n\(shape(v, indent: indent + "  "))\n\(indent)}" }
            return "\(indent)\(k): \(type(of: v))"
        }.joined(separator: "\n")
    default: return "\(indent)\(type(of: value))"
    }
}

func describeTile(_ t: [String: Any]) -> String {
    let td = t["tile-data"] as? [String: Any] ?? [:]
    let fd = td["file-data"] as? [String: Any] ?? [:]
    return "type=\(t["tile-type"] ?? "-") bundle=\(td["bundle-identifier"] ?? "-") urlType=\(fd["_CFURLStringType"] ?? "-") url=\(fd["_CFURLString"] ?? "-")"
}

switch CommandLine.arguments.dropFirst().first {
case "dump":
    let apps = readArray("persistent-apps"), others = readArray("persistent-others")
    print("persistent-apps: \(apps.count) entries; persistent-others: \(others.count) entries")
    print("tile-types in apps: \(Set(apps.map { "\($0["tile-type"] ?? "nil")" }))")
    for t in apps { print("  " + describeTile(t)) }
    if let first = apps.first(where: { $0["tile-type"] as? String == "file-tile" }) {
        print("--- shape of an app tile ---\n" + shape(first))
    }
    if let spacer = apps.first(where: { ($0["tile-type"] as? String)?.contains("spacer") == true }) {
        print("--- shape of a spacer ---\n" + shape(spacer))
    }
    for t in others { print("  other: type=\(t["tile-type"] ?? "-")") }
    let topKeys = (CFPreferencesCopyKeyList(dock, kCFPreferencesCurrentUser, kCFPreferencesAnyHost) as? [String] ?? []).sorted()
    print("top-level keys: \(topKeys)")
case "roundtrip":
    guard let before = readArrayIfPresent("persistent-apps") else {
        print("abort: couldn't read persistent-apps; nothing was written"); exit(1)
    }
    print("backed up to \(backUpDockOrExit().path)")
    CFPreferencesSetAppValue("persistent-apps" as CFString, before as CFArray, dock)
    print("synchronize: \(CFPreferencesAppSynchronize(dock))")
    let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/killall"); p.arguments = ["Dock"]
    try p.run(); p.waitUntilExit(); print("killall Dock exit \(p.terminationStatus)")
    Thread.sleep(forTimeInterval: 4)
    let after = readArray("persistent-apps")
    let ids: ([[String: Any]]) -> [String] = { $0.map { ($0["tile-data"] as? [String: Any])?["bundle-identifier"] as? String ?? "?" } }
    print("count before \(before.count) after \(after.count); same order: \(ids(before) == ids(after))")
    print("deep equal: \(NSArray(array: before).isEqual(to: after))")
case "wallpaper":
    for s in NSScreen.screens {
        let url = NSWorkspace.shared.desktopImageURL(for: s)
        print("screen \(s.localizedName): \(url?.absoluteString ?? "nil") exists=\(url.map { FileManager.default.fileExists(atPath: $0.path) } ?? false)")
        print("  options: \(NSWorkspace.shared.desktopImageOptions(for: s) ?? [:])")
    }
default:
    print("usage: spike.swift dump|roundtrip|wallpaper")
}
