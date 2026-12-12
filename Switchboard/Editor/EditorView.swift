import SwiftUI
import SwitchboardCore

/// The editor window: modes on the left, the selected mode's settings on the right.
struct EditorView: View {
    @Environment(AppModel.self) private var model
    @Environment(WindowManager.self) private var windows
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("editorSelection") private var storedSelection = ""
    @State private var selection: UUID?

    /// Snapshots pass an explicit selection; the app reads the stored one.
    var initialSelection: UUID?

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                ForEach(model.library.modes) { mode in
                    Label(mode.name.isEmpty ? "Untitled" : mode.name, systemImage: mode.displaySymbol)
                        .tag(mode.id)
                }
            }
            .animation(Theme.Motion.resolve(Theme.Motion.standard, reduceMotion: reduceMotion),
                       value: model.library.modes.map(\.id))
            .navigationSplitViewColumnWidth(min: 180, ideal: 210, max: 280)
            .toolbar {
                ToolbarItem {
                    Button("New Mode", systemImage: "plus", action: addMode)
                        .help("New mode")
                }
            }
        } detail: {
            if let id = effectiveSelection {
                ModeDetailView(modeID: id).id(id)
            } else {
                ContentUnavailableView("Select a mode", systemImage: "slider.horizontal.3")
                    .foregroundStyle(.secondary)
            }
        }
        .onAppear {
            let wanted = windows.requestedSelection ?? initialSelection ?? UUID(uuidString: storedSelection)
            // A remembered mode that no longer exists falls back to Home, so the sidebar always shows a selection.
            selection = wanted.flatMap { id in model.library.modes.contains { $0.id == id } ? id : nil }
                ?? model.library.home.id
            windows.consumeRequestedSelection()
        }
        .onChange(of: windows.requestedSelection) { _, new in
            guard let new else { return }
            selection = new
            windows.consumeRequestedSelection()
        }
        .onChange(of: model.library.modes.map(\.id)) { _, ids in
            if let selection, !ids.contains(selection) { self.selection = model.library.home.id }
        }
        .onChange(of: selection) { _, new in
            // Snapshot runs pass an explicit selection and must not overwrite the real remembered one.
            if let new, initialSelection == nil { storedSelection = new.uuidString }
        }
    }

    /// Falls back to Home when nothing is selected or the selection was deleted.
    private var effectiveSelection: UUID? {
        if let selection, model.library.modes.contains(where: { $0.id == selection }) { return selection }
        return model.library.home.id
    }

    private func addMode() {
        let id = model.addMode(name: "New Mode", symbol: nil)
        withAnimation(Theme.Motion.resolve(Theme.Motion.standard, reduceMotion: reduceMotion)) {
            selection = id
        }
    }
}
