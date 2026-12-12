import Foundation
import Testing
@testable import SwitchboardCore

private func app(_ id: String, _ name: String) -> CatalogApp {
    CatalogApp(bundleID: id, name: name, url: URL(fileURLWithPath: "/Applications/\(name).app"))
}

@Test func catalogPutsOpenAppsFirstAndLeavesOutAppsTheModeHas() {
    let installed = [app("com.z", "Zed"), app("com.notes", "Notes"), app("com.mail", "Mail"), app("com.arc", "arc")]
    let running = [app("com.notes", "Notes"), app("com.calc", "Calculator")]

    let sections = AppCatalog.sections(installed: installed, running: running, excluding: ["com.mail"])

    #expect(sections.running.map(\.bundleID) == ["com.calc", "com.notes"])
    // Sorted the way Finder sorts names (case-insensitive); open apps and Mail are not repeated.
    #expect(sections.other.map(\.bundleID) == ["com.arc", "com.z"])
}

@Test func catalogKeepsTheFirstCopyOfAnAppFoundTwice() {
    let installed = [app("com.dup", "Dup"), CatalogApp(bundleID: "com.dup", name: "Dup copy", url: URL(fileURLWithPath: "/Users/me/Applications/Dup.app"))]

    let sections = AppCatalog.sections(installed: installed, running: [], excluding: [])

    #expect(sections.other.map(\.name) == ["Dup"])
}

@Test func catalogSearchMatchesAnyPartOfTheNameIgnoringCase() {
    let apps = [app("com.vs", "Visual Studio Code"), app("com.x", "Xcode"), app("com.n", "Notes")]

    #expect(AppCatalog.filter(apps, query: "CODE").map(\.bundleID) == ["com.vs", "com.x"])
    #expect(AppCatalog.filter(apps, query: "  ").map(\.bundleID) == ["com.vs", "com.x", "com.n"])
}
