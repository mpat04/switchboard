import AppKit
import SwiftUI
import SwitchboardCore
import UniformTypeIdentifiers

/// Pick any number of apps in one go: tick rows, then Add. Apps open right now are listed first.
struct AppPickerSheet: View {
    /// Bundle IDs the mode already has; they are not offered again.
    let existing: Set<String>
    let onAdd: ([CatalogApp]) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var installed: [CatalogApp]?
    @State private var running: [CatalogApp] = []
    /// Apps chosen through Other…, shown alongside the installed ones.
    @State private var extra: [CatalogApp] = []
    /// In the order they were ticked, which is the order they join the Dock.
    @State private var selected: [CatalogApp] = []
    @State private var query = ""
    @FocusState private var searchFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            content
            Divider()
            footer
        }
        .frame(width: 440, height: 540)
        .task {
            running = Self.runningApps()
            searchFocused = true
            installed = await Task.detached(priority: .userInitiated) { Self.scanInstalledApps() }.value
        }
    }

    // MARK: Parts

    private var header: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            Text("Add Apps").font(.headline)
            HStack(spacing: Theme.Spacing.sm) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Search apps", text: $query)
                    .textFieldStyle(.plain)
                    .focused($searchFocused)
                    .onSubmit(addAndClose)
            }
            .padding(.horizontal, Theme.Spacing.sm)
            .frame(height: 30)
            .background(RoundedRectangle(cornerRadius: Theme.Radius.row).fill(.quaternary.opacity(0.6)))
        }
        .padding(Theme.Spacing.lg)
    }

    @ViewBuilder private var content: some View {
        if let installed {
            // Finder is always in the Dock, so it is never offered.
            let sections = AppCatalog.sections(installed: extra + installed, running: running,
                                               excluding: existing.union(["com.apple.finder"]))
            let open = AppCatalog.filter(sections.running, query: query)
            let other = AppCatalog.filter(sections.other, query: query)
            if open.isEmpty && other.isEmpty {
                ContentUnavailableView.search(text: query)
            } else {
                List {
                    if !open.isEmpty {
                        Section("Open Now") { ForEach(open) { row($0) } }
                    }
                    if !other.isEmpty {
                        Section("Applications") { ForEach(other) { row($0) } }
                    }
                }
                .listStyle(.inset)
                .scrollContentBackground(.hidden)
            }
        } else {
            ProgressView().controlSize(.small).frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func row(_ app: CatalogApp) -> some View {
        let isSelected = selected.contains { $0.bundleID == app.bundleID }
        return Button { toggle(app) } label: {
            HStack(spacing: Theme.Spacing.md) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: app.url.path))
                    .resizable()
                    .frame(width: 22, height: 22)
                Text(app.name).lineLimit(1)
                Spacer(minLength: Theme.Spacing.sm)
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.body)
                    .foregroundStyle(isSelected ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.tertiary))
                    .contentTransition(.symbolEffect(.replace))
            }
            .frame(height: 30)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(app.name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var footer: some View {
        HStack(spacing: Theme.Spacing.sm) {
            Button("Other…", action: chooseOther)
                .help("Choose an app that isn't in Applications")
            Spacer()
            Button("Cancel", role: .cancel) { dismiss() }
                .keyboardShortcut(.cancelAction)
            Button(addTitle, action: addAndClose)
                .keyboardShortcut(.defaultAction)
                .disabled(selected.isEmpty)
        }
        .padding(Theme.Spacing.lg)
    }

    private var addTitle: String {
        switch selected.count {
        case 0, 1: "Add App"
        default: "Add \(selected.count) Apps"
        }
    }

    // MARK: Actions

    private func toggle(_ app: CatalogApp) {
        withAnimation(Theme.Motion.resolve(Theme.Motion.quick, reduceMotion: reduceMotion)) {
            if let index = selected.firstIndex(where: { $0.bundleID == app.bundleID }) {
                selected.remove(at: index)
            } else {
                selected.append(app)
            }
        }
    }

    private func addAndClose() {
        guard !selected.isEmpty else { return }
        onAdd(selected)
        dismiss()
    }

    /// For apps outside the usual folders: they are ticked and listed, not added straight away.
    private func chooseOther() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.prompt = "Choose"
        guard panel.runModal() == .OK else { return }
        for app in panel.urls.compactMap(Self.catalogApp(at:)) where !existing.contains(app.bundleID) {
            if !(extra + (installed ?? [])).contains(where: { $0.bundleID == app.bundleID }) { extra.append(app) }
            if !selected.contains(where: { $0.bundleID == app.bundleID }) { selected.append(app) }
        }
    }

    // MARK: Finding apps

    private static func runningApps() -> [CatalogApp] {
        NSWorkspace.shared.runningApplications.compactMap { app in
            guard app.activationPolicy == .regular, let id = app.bundleIdentifier, id != Bundle.main.bundleIdentifier,
                  let url = app.bundleURL else { return nil }
            return CatalogApp(bundleID: id, name: app.localizedName ?? url.deletingPathExtension().lastPathComponent, url: url)
        }
    }

    /// Apps in the Applications folders (and one folder deep, for suites like Adobe's), read off the main thread.
    private nonisolated static func scanInstalledApps() -> [CatalogApp] {
        let fm = FileManager.default
        let roots = [URL(fileURLWithPath: "/Applications"), URL(fileURLWithPath: "/System/Applications"),
                     fm.homeDirectoryForCurrentUser.appendingPathComponent("Applications")]
        var apps: [CatalogApp] = []
        for root in roots {
            guard let walker = fm.enumerator(at: root, includingPropertiesForKeys: nil,
                                             options: [.skipsHiddenFiles, .skipsPackageDescendants]) else { continue }
            for case let url as URL in walker {
                if walker.level > 2 { walker.skipDescendants(); continue }
                if url.pathExtension == "app", let app = catalogApp(at: url) { apps.append(app) }
            }
        }
        return apps
    }

    private nonisolated static func catalogApp(at url: URL) -> CatalogApp? {
        guard let id = Bundle(url: url)?.bundleIdentifier else { return nil }
        let name = (FileManager.default.displayName(atPath: url.path) as NSString).deletingPathExtension
        return CatalogApp(bundleID: id, name: name, url: url)
    }
}
