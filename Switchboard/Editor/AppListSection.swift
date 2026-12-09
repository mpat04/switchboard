import AppKit
import SwiftUI
import SwitchboardCore
import UniformTypeIdentifiers

/// The rows of the "Dock apps" section: reorderable apps plus an Add App… button.
struct AppListSection: View {
    @Binding var apps: [ModeApp]
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if !apps.isEmpty {
                // A List (not a bare ForEach in the Form) is what makes `.onMove` drag-reordering work on macOS.
                List {
                    ForEach($apps) { $app in
                        AppRow(app: $app, isFound: model.resolvedAppURL(app.bundleID) != nil,
                               icon: icon(for: app)) { remove(app) }
                            .listRowInsets(EdgeInsets(top: 0, leading: 3, bottom: 0, trailing: 4))
                            .listRowSeparator(.hidden)
                            .frame(height: Self.rowHeight)
                            .contextMenu {
                                Button("Move Up") { move(app, by: -1) }
                                    .disabled(apps.first?.bundleID == app.bundleID)
                                Button("Move Down") { move(app, by: 1) }
                                    .disabled(apps.last?.bundleID == app.bundleID)
                            }
                            .accessibilityAction(named: "Move Up") { move(app, by: -1) }
                            .accessibilityAction(named: "Move Down") { move(app, by: 1) }
                    }
                    .onMove { apps.move(fromOffsets: $0, toOffset: $1) }
                }
                .listStyle(.plain)
                .scrollDisabled(true)
                .scrollContentBackground(.hidden)
                .frame(height: CGFloat(apps.count) * Self.rowHeight)
            }
            Button("Add App…", systemImage: "plus", action: addApps)
        }
        .animation(Theme.Motion.resolve(Theme.Motion.standard, reduceMotion: reduceMotion), value: apps.map(\.bundleID))
    }

    private static let rowHeight: CGFloat = 32

    private func move(_ app: ModeApp, by delta: Int) {
        guard let index = apps.firstIndex(where: { $0.bundleID == app.bundleID }) else { return }
        let target = index + delta
        guard apps.indices.contains(target) else { return }
        apps.swapAt(index, target)
    }

    private func icon(for app: ModeApp) -> NSImage {
        if let url = model.resolvedAppURL(app.bundleID) { return NSWorkspace.shared.icon(forFile: url.path) }
        return NSWorkspace.shared.icon(for: .applicationBundle)
    }

    private func remove(_ app: ModeApp) {
        apps.removeAll { $0.bundleID == app.bundleID }
    }

    private func addApps() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.prompt = "Add"
        guard panel.runModal() == .OK else { return }
        var updated = apps
        for url in panel.urls {
            guard let bundle = Bundle(url: url), let id = bundle.bundleIdentifier,
                  !updated.contains(where: { $0.bundleID == id }) else { continue }
            let name = (bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
                ?? (bundle.object(forInfoDictionaryKey: "CFBundleName") as? String)
                ?? url.deletingPathExtension().lastPathComponent
            updated.append(ModeApp(bundleID: id, name: name, openOnSwitch: true))
        }
        apps = updated
    }
}

private struct AppRow: View {
    @Binding var app: ModeApp
    let isFound: Bool
    let icon: NSImage
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: Theme.Spacing.md) {
            Image(nsImage: icon).resizable().frame(width: 20, height: 20)
            Text(app.name).lineLimit(1)
            if !isFound {
                Text("Not found")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, Theme.Spacing.sm)
                    .padding(.vertical, 1)
                    .background(Capsule().fill(Color(nsColor: .quaternarySystemFill)))
            }
            Spacer(minLength: Theme.Spacing.sm)
            Text("Open on switch").font(.callout).foregroundStyle(.secondary)
            Toggle("Open on switch", isOn: $app.openOnSwitch)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.mini)
            Button(action: onRemove) {
                Image(systemName: "minus.circle.fill").foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help("Remove \(app.name)")
            .accessibilityLabel("Remove \(app.name)")
        }
    }
}
