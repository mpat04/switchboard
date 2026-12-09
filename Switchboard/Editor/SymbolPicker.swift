import SwiftUI

/// A grid of mode symbols. Usable inline or inside a popover.
struct SymbolPicker: View {
    @Binding var selection: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let columns = Array(repeating: GridItem(.fixed(32), spacing: Theme.Spacing.xs), count: 8)

    var body: some View {
        LazyVGrid(columns: columns, spacing: Theme.Spacing.xs) {
            ForEach(Theme.modeSymbols, id: \.self) { symbol in
                SymbolCell(symbol: symbol, isSelected: selection == symbol) { selection = symbol }
            }
        }
        .padding(Theme.Spacing.md)
        .animation(Theme.Motion.resolve(Theme.Motion.quick, reduceMotion: reduceMotion), value: selection)
    }
}

private struct SymbolCell: View {
    let symbol: String
    let isSelected: Bool
    let action: () -> Void
    @State private var hovering = false

    private var label: String {
        symbol.replacingOccurrences(of: ".fill", with: "").replacingOccurrences(of: ".", with: " ")
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 14))
                .foregroundStyle(isSelected ? Color.accentColor : .primary)
                .frame(width: 32, height: 32)
                .background(
                    RoundedRectangle(cornerRadius: Theme.Radius.row, style: .continuous)
                        .fill(Color.primary.opacity(hovering && !isSelected ? 0.08 : 0))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.Radius.row, style: .continuous)
                        .strokeBorder(Color.accentColor, lineWidth: 2)
                        .opacity(isSelected ? 1 : 0)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(label)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
