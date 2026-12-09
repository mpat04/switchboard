import KeyboardShortcuts
import SwiftUI
import SwitchboardCore

/// Editor for one mode. Every edit goes to `AppModel.update` immediately.
struct ModeDetailView: View {
    let modeID: UUID
    @Environment(AppModel.self) private var model
    @State private var showSymbols = false
    @State private var confirmDelete = false
    @State private var wallpaperError: String?

    private var mode: Mode? { model.library.modes.first { $0.id == modeID } }

    private func binding<T>(_ keyPath: WritableKeyPath<Mode, T>, fallback: T) -> Binding<T> {
        Binding(
            get: { mode?[keyPath: keyPath] ?? fallback },
            set: { value in
                guard var current = mode else { return }
                current[keyPath: keyPath] = value
                model.update(current)
            })
    }

    var body: some View {
        if let mode {
            Form {
                Section("Mode") {
                    TextField("Name", text: binding(\.name, fallback: ""))
                    LabeledContent("Symbol") {
                        Button { showSymbols = true } label: {
                            Image(systemName: mode.displaySymbol)
                                .font(.system(size: 14))
                                .frame(width: 28, height: 22)
                        }
                        .accessibilityLabel("Symbol")
                        .help("Choose a symbol")
                        .popover(isPresented: $showSymbols, arrowEdge: .bottom) {
                            SymbolPicker(selection: binding(\.symbol, fallback: nil))
                        }
                    }
                }
                Section("Dock apps") {
                    AppListSection(apps: binding(\.apps, fallback: []))
                }
                Section("Look") {
                    WallpaperField(url: mode.wallpaperURL, isHome: mode.isHome, onChoose: { applyWallpaper($0) }) {
                        applyWallpaper(nil)
                    }
                    if let wallpaperError {
                        Text(wallpaperError).font(.callout).foregroundStyle(.secondary)
                    }
                    Picker("Appearance", selection: binding(\.appearance, fallback: .light)) {
                        Label("Light", systemImage: "sun.max").tag(Appearance.light)
                        Label("Dark", systemImage: "moon").tag(Appearance.dark)
                    }
                    .pickerStyle(.segmented)
                }
                Section("Hotkey") {
                    LabeledContent("Shortcut") {
                        KeyboardShortcuts.Recorder(for: HotkeyRegistrar.name(for: mode.id)) { shortcut in
                            guard var current = self.mode else { return }
                            current.hotkey = shortcut.map {
                                Hotkey(carbonKeyCode: $0.carbonKeyCode, carbonModifiers: $0.carbonModifiers)
                            }
                            model.update(current)
                        }
                        .id(mode.id)
                    }
                }
                Section("Strictness") {
                    if mode.isHome {
                        Text("Home never restricts apps.").foregroundStyle(.secondary)
                    } else {
                        StrictnessPicker(selection: binding(\.strictness, fallback: .gentleGuard))
                    }
                }
                if !mode.isHome {
                    Section {
                        Button("Delete Mode", role: .destructive) { confirmDelete = true }
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle(mode.name.isEmpty ? "Untitled" : mode.name)
            .confirmationDialog("Delete “\(mode.name.isEmpty ? "Untitled" : mode.name)”?", isPresented: $confirmDelete) {
                Button("Delete", role: .destructive) { Task { await model.deleteMode(modeID) } }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This can't be undone.")
            }
        }
    }

    private func applyWallpaper(_ url: URL?) {
        do {
            try model.setWallpaper(url, for: modeID)
            wallpaperError = nil
        } catch {
            wallpaperError = "That image couldn't be copied: \(error.localizedDescription)"
        }
    }
}
