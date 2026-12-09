import SwiftUI
import SwitchboardCore

/// One mode in the menu panel. The active highlight slides between rows via the shared namespace.
struct ModeRow: View {
    let mode: Mode
    let isActive: Bool
    let isSwitching: Bool
    let highlight: Namespace.ID
    let action: () -> Void

    @State private var isHovering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.Spacing.sm) {
                Image(systemName: mode.displaySymbol)
                    .font(.body)
                    .foregroundStyle(isActive ? Color.accentColor : .secondary)
                    .frame(width: 22)
                Text(mode.name)
                    .lineLimit(1)
                Spacer(minLength: Theme.Spacing.sm)
                if isSwitching {
                    ProgressView().controlSize(.small)
                } else if let hotkey = mode.hotkey {
                    Text(HotkeyRegistrar.display(hotkey))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, Theme.Spacing.sm)
            .frame(height: 34)
            .background {
                ZStack {
                    if isHovering && !isActive {
                        RoundedRectangle(cornerRadius: Theme.Radius.row).fill(.primary.opacity(0.06))
                    }
                    if isActive {
                        let fill = RoundedRectangle(cornerRadius: Theme.Radius.row).fill(Color.accentColor.opacity(0.14))
                        if reduceMotion {
                            fill.transition(.opacity)   // crossfade instead of sliding
                        } else {
                            fill.matchedGeometryEffect(id: "activeHighlight", in: highlight)
                        }
                    }
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.row))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(Theme.Motion.resolve(Theme.Motion.quick, reduceMotion: reduceMotion)) { isHovering = hovering }
        }
        .accessibilityLabel("\(mode.name) mode")
        .accessibilityAddTraits(isActive ? .isSelected : [])
    }
}
