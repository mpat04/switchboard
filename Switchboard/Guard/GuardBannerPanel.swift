import AppKit
import SwiftUI

/// Shows one guard banner at a time; a new one replaces the old.
@MainActor final class GuardBannerPresenter {
    static let autoDismissAfter: Duration = .seconds(8)
    private static let size = NSSize(width: GuardBannerLayout.panelSize.width,
                                     height: GuardBannerLayout.panelSize.height)

    private var panel: GuardBannerPanel?
    private var state: GuardBannerState?
    private var dismissTask: Task<Void, Never>?

    func show(appName: String, modeName: String, icon: NSImage,
              onHide: @escaping () -> Void, onAllow: @escaping () -> Void) {
        closeNow()

        let state = GuardBannerState()
        let view = GuardBannerView(
            appName: appName, modeName: modeName, appIcon: icon, state: state,
            onHide: { [weak self] in onHide(); self?.dismiss() },
            onAllow: { [weak self] in onAllow(); self?.dismiss() })
        let panel = GuardBannerPanel(contentView: NSHostingView(rootView: view))
        panel.setFrame(Self.frame(), display: false)
        panel.ignoresMouseEvents = false
        panel.orderFrontRegardless()
        self.panel = panel
        self.state = state

        // Flip on the next turn so SwiftUI animates the entrance.
        Task { @MainActor in state.isShown = true }

        dismissTask = Task { [weak self] in
            try? await Task.sleep(for: Self.autoDismissAfter)
            guard !Task.isCancelled else { return }
            self?.dismiss()
        }
    }

    /// Animates out, then removes the panel.
    func dismiss() {
        dismissTask?.cancel()
        dismissTask = nil
        guard let panel, let state else { return }
        panel.ignoresMouseEvents = true
        state.isShown = false
        self.panel = nil
        self.state = nil
        Task {
            try? await Task.sleep(for: .milliseconds(300))
            panel.orderOut(nil)
        }
    }

    private func closeNow() {
        dismissTask?.cancel()
        dismissTask = nil
        panel?.orderOut(nil)
        panel = nil
        state = nil
    }

    /// Top-centre of the screen with the mouse. The panel top meets the menu bar; the card sits
    /// `gapBelowMenuBar` below it (the room above the card is the enter slide).
    private static func frame() -> NSRect {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
        let area = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        return NSRect(x: area.midX - size.width / 2,
                      y: area.maxY - size.height,
                      width: size.width, height: size.height)
    }
}

final class GuardBannerPanel: NSPanel {
    init(contentView: NSView) {
        super.init(contentRect: NSRect(origin: .zero, size: GuardBannerLayout.panelSize),
                   styleMask: [.nonactivatingPanel, .borderless],
                   backing: .buffered, defer: false)
        level = .statusBar
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        self.contentView = contentView
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}
