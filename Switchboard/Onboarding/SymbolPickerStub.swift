// DELETE AT MERGE: stub for Editor/SymbolPicker.swift (Task 8)
import SwiftUI

/// Placeholder with the real picker's signature: a grid of the shared mode symbols.
struct SymbolPicker: View {
    @Binding var selection: String?

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(32), spacing: Theme.Spacing.xs), count: 8),
                  spacing: Theme.Spacing.xs) {
            ForEach(Theme.modeSymbols, id: \.self) { symbol in
                Button { selection = symbol } label: {
                    Image(systemName: symbol)
                        .frame(width: 32, height: 32)
                        .foregroundStyle(selection == symbol ? Color.accentColor : .secondary)
                        .background(selection == symbol ? Color.accentColor.opacity(0.14) : .clear,
                                    in: RoundedRectangle(cornerRadius: Theme.Radius.row))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(symbol)
            }
        }
    }
}
