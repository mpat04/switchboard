import SwiftUI
import SwitchboardCore

/// The menu bar popover: current mode, the mode list, and a few app commands.
struct MenuPanel: View {
    @Environment(AppModel.self) private var model
    @Environment(WindowManager.self) private var windows
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var highlight

    var body: some View {
        let active = model.library.activeMode
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            header(active)
            VStack(spacing: 2) {
                ForEach(model.library.modes) { mode in
                    ModeRow(mode: mode, isActive: mode.id == active.id, isSwitching: model.switchingTo == mode.id,
                            highlight: highlight) {
                        Task { await model.switchTo(mode.id) }
                    }
                }
            }
            .animation(Theme.Motion.resolve(Theme.Motion.emphasized, reduceMotion: reduceMotion),
                       value: model.library.activeModeID)
            if let status = statusText {
                Label(status, systemImage: "exclamationmark.triangle")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
            }
            Divider()
            VStack(spacing: 2) {
                PanelButton(title: "Edit Modes…", shortcut: "⌘,") { windows.showEditor() }
                    .keyboardShortcut(",")
                PanelButton(title: "Welcome Tour", shortcut: nil) { windows.showOnboarding() }
                PanelButton(title: "Quit Switchboard", shortcut: "⌘Q") { NSApplication.shared.terminate(nil) }
                    .keyboardShortcut("q")
            }
        }
        .padding(Theme.Spacing.md)
        .frame(width: 300)
        .animation(Theme.Motion.resolve(Theme.Motion.standard, reduceMotion: reduceMotion), value: statusText)
    }

    private func header(_ active: Mode) -> some View {
        HStack(spacing: Theme.Spacing.md) {
            Image(systemName: active.displaySymbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color.accentColor)
                .contentTransition(reduceMotion ? .opacity : .symbolEffect(.replace))
                .frame(width: 28, height: 28)
                .background(Circle().fill(Color.accentColor.opacity(0.14)))
            VStack(alignment: .leading, spacing: 0) {
                Text("Switchboard").font(.system(size: 11)).foregroundStyle(.secondary)
                Text(active.name).font(.title3.weight(.semibold)).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
        .animation(Theme.Motion.resolve(Theme.Motion.standard, reduceMotion: reduceMotion), value: active.id)
    }

    /// A store warning wins; otherwise the last switch's most useful problem, if any.
    private var statusText: String? {
        if let warning = model.storeWarning { return warning }
        guard let report = model.lastReport else { return nil }
        let missing = report.missingApps.count
        if missing > 0 { return missing == 1 ? "1 app not found" : "\(missing) apps not found" }
        return report.failedSteps.first
    }
}

/// A menu-style row: label on the left, optional shortcut hint on the right, hover highlight.
private struct PanelButton: View {
    let title: String
    let shortcut: String?
    let action: () -> Void

    @State private var isHovering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            HStack {
                Text(title)
                Spacer()
                if let shortcut {
                    Text(shortcut).font(.callout).foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, Theme.Spacing.sm)
            .frame(height: 28)
            .background(RoundedRectangle(cornerRadius: Theme.Radius.row)
                .fill(.primary.opacity(isHovering ? 0.06 : 0)))
            .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.row))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(Theme.Motion.resolve(Theme.Motion.quick, reduceMotion: reduceMotion)) { isHovering = hovering }
        }
    }
}
