import Foundation

/// One app the Add Apps picker can offer.
public struct CatalogApp: Equatable, Identifiable, Sendable {
    public var id: String { bundleID }
    public let bundleID: String
    public let name: String
    public let url: URL

    public init(bundleID: String, name: String, url: URL) {
        self.bundleID = bundleID
        self.name = name
        self.url = url
    }
}

/// The Add Apps picker's list: apps open right now first, then every other installed app.
public enum AppCatalog {
    /// Both sections sorted by name, each app once (the first copy found wins), apps in `excluding` left out.
    public static func sections(installed: [CatalogApp], running: [CatalogApp],
                                excluding: Set<String>) -> (running: [CatalogApp], other: [CatalogApp]) {
        let open = unique(running, excluding: excluding)
        let other = unique(installed, excluding: excluding.union(open.map(\.bundleID)))
        return (sorted(open), sorted(other))
    }

    /// Apps whose name contains `query`, ignoring case and accents; a blank query keeps them all.
    public static func filter(_ apps: [CatalogApp], query: String) -> [CatalogApp] {
        let query = query.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return apps }
        return apps.filter { $0.name.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
    }

    private static func unique(_ apps: [CatalogApp], excluding: Set<String>) -> [CatalogApp] {
        var seen = excluding
        return apps.filter { seen.insert($0.bundleID).inserted }
    }

    private static func sorted(_ apps: [CatalogApp]) -> [CatalogApp] {
        apps.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}
