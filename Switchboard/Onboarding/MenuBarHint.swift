import SwiftUI

/// A faux menu bar with Switchboard's icon highlighted and an arrow that nudges up twice, once, on appear.
struct MenuBarHint: View {
    @State private var nudge: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: Theme.Spacing.lg) {
            Image(systemName: "wifi")
            Image(systemName: "battery.100")
            Image(nsImage: MenuBarIcon.image)
                .renderingMode(.template)
                .padding(.horizontal, Theme.Spacing.xs)
                .background(.primary.opacity(0.12), in: RoundedRectangle(cornerRadius: 6))
                .overlay(alignment: .bottom) {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color.accentColor)
                        .offset(y: 24 + nudge)
                }
            Text("9:41")
        }
        .font(.system(size: 13))
        .foregroundStyle(.primary)
        .padding(.horizontal, Theme.Spacing.lg)
        .frame(width: 260, height: 28, alignment: .trailing)
        .background(.bar, in: RoundedRectangle(cornerRadius: Theme.Radius.row))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.row).strokeBorder(Color(nsColor: .separatorColor)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Switchboard's icon in the menu bar")
        .task {
            guard !reduceMotion else { return }
            let nudge = Theme.Motion.resolve(Theme.Motion.standard, reduceMotion: reduceMotion)
            do {
                try await Task.sleep(for: .milliseconds(450))
                // Up, down, up, down: two nudges, then it rests. Finite, never loops; stops if the view goes away.
                for offset: CGFloat in [-3, 0, -3, 0] {
                    withAnimation(nudge) { self.nudge = offset }
                    try await Task.sleep(for: .milliseconds(280))
                }
            } catch {}
        }
    }
}
