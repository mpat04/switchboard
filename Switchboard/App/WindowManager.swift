import AppKit
import Observation
import SwiftUI

/// Owns the editor and onboarding windows: one of each, reused and brought to front.
@Observable @MainActor final class WindowManager {
    /// The mode the editor was asked to open on; the editor view reads this.
    private(set) var requestedSelection: UUID?

    @ObservationIgnored private let model: AppModel
    @ObservationIgnored private var editorWindow: NSWindow?
    @ObservationIgnored private var onboardingWindow: NSWindow?
    @ObservationIgnored private var onboardingCloseToken: NSObjectProtocol?

    init(model: AppModel) {
        self.model = model
    }

    /// The editor calls this once it has applied `requestedSelection`, so a repeat request fires again.
    func consumeRequestedSelection() { requestedSelection = nil }

    func showEditor(selecting id: UUID? = nil) {
        requestedSelection = id
        if editorWindow == nil {
            let window = NSWindow(contentViewController: NSHostingController(rootView: editorContent))
            window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
            window.title = "Switchboard"
            window.toolbarStyle = .unified
            window.contentMinSize = NSSize(width: 760, height: 520)
            window.setContentSize(NSSize(width: 860, height: 580))
            window.isReleasedWhenClosed = false
            window.center()
            editorWindow = window
        }
        present(editorWindow)
    }

    func showOnboarding() {
        if onboardingWindow == nil {
            let window = NSWindow(contentViewController: NSHostingController(rootView: AnyView(onboardingContent)))
            window.styleMask = [.titled, .closable, .fullSizeContentView]
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.setContentSize(NSSize(width: 560, height: 460))
            window.isMovableByWindowBackground = true
            window.isReleasedWhenClosed = false
            window.center()
            // Closing early counts as finished, and drops the window so the tour restarts at step 1 next time.
            onboardingCloseToken = NotificationCenter.default.addObserver(
                forName: NSWindow.willCloseNotification, object: window, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.model.completeOnboarding() // the only place the tour is marked complete
                    self.onboardingWindow = nil
                    if let token = self.onboardingCloseToken { NotificationCenter.default.removeObserver(token) }
                    self.onboardingCloseToken = nil
                }
            }
            onboardingWindow = window
        } else if let controller = onboardingWindow?.contentViewController as? NSHostingController<AnyView> {
            // Already open: start the tour over at step 1.
            controller.rootView = AnyView(onboardingContent.id(UUID()))
        }
        present(onboardingWindow)
    }

    func closeOnboarding() {
        onboardingWindow?.close()
    }

    private func present(_ window: NSWindow?) {
        guard let window else { return }
        if window.isMiniaturized { window.deminiaturize(nil) }
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    private var editorContent: some View {
        EditorView().environment(model).environment(self)
    }

    private var onboardingContent: some View {
        OnboardingView().environment(model).environment(self)
    }
}
