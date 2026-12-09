import SwiftUI
import AppKit

/// Drives the banner's enter and exit transitions.
@MainActor @Observable final class GuardBannerState {
    var isShown = false
}

/// Sizes shared by the banner view and its panel.
enum GuardBannerLayout {
    static let cardSize = CGSize(width: 420, height: 88)
    static let slide: CGFloat = 12
    static let panelSize = CGSize(width: cardSize.width, height: cardSize.height + slide)
}

extension EnvironmentValues {
    /// False only in snapshot renders: ImageRenderer cannot draw Liquid Glass (it comes out blank).
    @Entry var guardBannerUsesGlass = true
}

private struct BannerSurface: ViewModifier {
    let radius: CGFloat
    @Environment(\.guardBannerUsesGlass) private var usesGlass

    func body(content: Content) -> some View {
        if usesGlass {
            content.glassEffect(.regular, in: .rect(cornerRadius: radius))
        } else {
            content.background(.regularMaterial, in: .rect(cornerRadius: radius))
        }
    }
}

/// The glass card shown when an app outside the active mode comes to the front.
struct GuardBannerView: View {
    let appName: String
    let modeName: String
    let appIcon: NSImage
    var state: GuardBannerState
    let onHide: () -> Void
    let onAllow: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var enter: Animation { Theme.Motion.resolve(Theme.Motion.emphasized, reduceMotion: reduceMotion) }
    private var exit: Animation { Theme.Motion.resolve(Theme.Motion.quick, reduceMotion: reduceMotion) }

    var body: some View {
        HStack(spacing: 12) {
            Image(nsImage: appIcon)
                .resizable()
                .frame(width: 32, height: 32)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 8) {
                Text("\(appName) isn't in \(modeName) mode")
                    .font(.headline)
                    .lineLimit(1)
                    .truncationMode(.tail)
                HStack(spacing: 8) {
                    Button("Hide again", action: onHide)
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.defaultAction)
                    Button("Allow this session", action: onAllow)
                        .buttonStyle(.bordered)
                }
                .controlSize(.small)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(width: GuardBannerLayout.cardSize.width, height: GuardBannerLayout.cardSize.height)
        .modifier(BannerSurface(radius: Theme.Radius.panel))
        .offset(y: reduceMotion ? 0 : (state.isShown ? 0 : -GuardBannerLayout.slide))
        .opacity(state.isShown ? 1 : 0)
        .animation(state.isShown ? enter : exit, value: state.isShown)
        // Card pinned to the bottom; the spare height above leaves room for the enter slide.
        .frame(width: GuardBannerLayout.panelSize.width, height: GuardBannerLayout.panelSize.height,
               alignment: .bottom)
    }

}

#Preview("Guard banner") {
    let state = GuardBannerState()
    state.isShown = true
    return GuardBannerView(appName: "Messages", modeName: "Work",
                           appIcon: NSImage(named: NSImage.applicationIconName) ?? NSImage(),
                           state: state, onHide: {}, onAllow: {})
        .padding(24)
}
