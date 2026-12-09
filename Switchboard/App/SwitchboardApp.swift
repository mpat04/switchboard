import SwiftUI

@main
struct SwitchboardApp: App {
    var body: some Scene {
        MenuBarExtra("Switchboard", systemImage: "switch.2") {
            Button("Quit Switchboard") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q")
        }
    }
}
