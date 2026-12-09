import SwiftUI
import SwitchboardCore

/// A radio list: each option has a title and a one-line description.
struct StrictnessPicker: View {
    @Binding var selection: Strictness
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let options: [(Strictness, String, String)] = [
        (.justHide, "Just hide", "Other apps are hidden. Bring them back any time."),
        (.gentleGuard, "Hide + gentle guard", "Hidden, and a small banner appears if one comes to the front."),
        (.quit, "Quit", "Other apps are asked to quit when you switch."),
        (.strictBlock, "Strict block", "Other apps quit, and quit again if opened, until you switch modes."),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            ForEach(Self.options, id: \.0) { option in
                StrictnessRow(title: option.1, detail: option.2, isSelected: selection == option.0) {
                    selection = option.0
                }
            }
        }
        .animation(Theme.Motion.resolve(Theme.Motion.quick, reduceMotion: reduceMotion), value: selection)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Strictness")
    }
}

private struct StrictnessRow: View {
    let title: String
    let detail: String
    let isSelected: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: Theme.Spacing.sm) {
                Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                    .frame(width: 16, height: 16)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                    Text(detail).font(.callout).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, Theme.Spacing.xs)
            .padding(.horizontal, Theme.Spacing.sm)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.row, style: .continuous)
                    .fill(Color.primary.opacity(hovering ? 0.06 : 0))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
