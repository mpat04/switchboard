import SwiftUI
import AppKit

/// Drives the banner's enter and exit transitions.
@MainActor @Observable final class GuardBannerState {
    var isShown = false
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

    // TODO(controller): use Theme.Motion.emphasized / .quick / resolve
    private var enter: Animation {
        reduceMotion ? .easeInOut(duration: 0.15) : .spring(response: 0.38, dampingFraction: 0.86)
    }
    private var exit: Animation {
        reduceMotion ? .easeInOut(duration: 0.15) : .snappy(duration: 0.18)
    }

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
        .frame(width: 420, height: 88)
        // TODO(controller): use Theme.Radius.panel (18)
        .glassEffect(.regular, in: .rect(cornerRadius: 18))
        .offset(y: reduceMotion ? 0 : (state.isShown ? 0 : -12))
        .opacity(state.isShown ? 1 : 0)
        .animation(state.isShown ? enter : exit, value: state.isShown)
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
