// Task 2 risk spike: how macOS 26 stores the Dock, wallpaper and appearance.
// Usage: swift scripts/spike.swift dump        (read-only)
//        swift scripts/spike.swift roundtrip   (writes persistent-apps back unchanged, restarts Dock)
//        swift scripts/spike.swift wallpaper   (read-only)
import AppKit
import Foundation

let dock = "com.apple.dock" as CFString

func readArray(_ key: String) -> [[String: Any]] {
    CFPreferencesAppSynchronize(dock)
    return CFPreferencesCopyAppValue(key as CFString, dock) as? [[String: Any]] ?? []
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
    let before = readArray("persistent-apps")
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
