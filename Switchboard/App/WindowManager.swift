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
            let window = NSWindow(contentViewController: NSHostingController(rootView: onboardingContent))
            window.styleMask = [.titled, .closable, .fullSizeContentView]
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.setContentSize(NSSize(width: 560, height: 460))
            window.isReleasedWhenClosed = false
            window.center()
            onboardingWindow = window
        }
        present(onboardingWindow)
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

    // Placeholder until Task 12 supplies the real view.
    private var onboardingContent: some View {
        Text("Welcome").environment(model).environment(self)
    }
}
