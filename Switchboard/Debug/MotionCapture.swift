#if DEBUG
import AppKit
import SwiftUI

/// `--capture-motion <dir>`: drives the real onboarding tour (preview data) in a window parked off-screen and saves
/// frames while each transition runs, plus the menu bar glyph at real size. Never reads or changes the real system.
enum MotionCapture {
    static func run(to directory: URL) {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        captureIcon(to: directory)
        captureTour(to: directory)
        captureStatusItem(to: directory)
        captureEditor(to: directory)
    }

    /// The editor opened the way the app opens it (no explicit selection), so a stale remembered selection is exercised.
    private static func captureEditor(to directory: URL) {
        let model = AppModel.preview()
        let root = EditorView().environment(model).environment(WindowManager(model: model))
        let hosting = NSHostingView(rootView: root)
        let window = NSWindow(contentRect: CGRect(x: -4000, y: -4000, width: 900, height: 640),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = hosting
        window.orderFrontRegardless()
        pump(0.8)
        save(hosting, "editor-live-selection", to: directory)
        window.orderOut(nil)
    }

    /// The real MenuBarExtra status item, rendered from its own status-bar window.
    private static func captureStatusItem(to directory: URL) {
        pump(1.0)
        let statusWindows = NSApp.windows.filter { String(describing: type(of: $0)).contains("StatusBar") }
        print("status windows: \(statusWindows.map { "\(type(of: $0)) \($0.frame)" })")
        for (index, window) in statusWindows.enumerated() {
            guard let view = window.contentView else { continue }
            print("status item appearance: \(view.effectiveAppearance.name.rawValue)")
            save(view, "statusitem-\(index)", to: directory)
        }
    }

    // MARK: Tour

    private static func captureTour(to directory: URL) {
        let model = AppModel.preview()
        let windows = WindowManager(model: model)
        let root = OnboardingView()
            .environment(model)
            .environment(windows)
        let hosting = NSHostingView(rootView: root)
        let window = NSWindow(contentRect: CGRect(x: -4000, y: -4000, width: 560, height: 460),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = hosting
        window.orderFrontRegardless()
        window.makeKey()
        pump(0.6)
        save(hosting, "tour-0-start", to: directory)

        // Forward 1→2, forward 2→3, then Back 3→2 to check the direction flips.
        press(window, key: "\r", code: 36)
        frames(hosting, prefix: "tour-1to2", to: directory)
        pump(0.3)
        press(window, key: "\r", code: 36)
        frames(hosting, prefix: "tour-2to3", to: directory)
        pump(0.3)
        click(window, at: CGPoint(x: 64, y: 36))   // the Back button, bottom left of the footer
        frames(hosting, prefix: "tour-3to2", to: directory)
        pump(0.3)
        press(window, key: "\r", code: 36)   // back to step 3
        pump(0.6)

        // A held Return: three presses 40 ms apart must advance exactly one step.
        pump(0.3)
        for _ in 0..<3 { press(window, key: "\r", code: 36); pump(0.04) }
        pump(0.6)
        save(hosting, "tour-heldreturn-result", to: directory)
        pump(1.5)
        save(hosting, "tour-step4-settled", to: directory)
        window.orderOut(nil)
    }

    private static func frames(_ view: NSView, prefix: String, to directory: URL) {
        for index in 0..<14 {
            save(view, String(format: "%@-%02d", prefix, index), to: directory)
            pump(0.03)
        }
    }

    private static func press(_ window: NSWindow, key: String, code: UInt16) {
        for type in [NSEvent.EventType.keyDown, .keyUp] {
            guard let event = NSEvent.keyEvent(with: type, location: .zero, modifierFlags: [], timestamp: 0,
                                               windowNumber: window.windowNumber, context: nil, characters: key,
                                               charactersIgnoringModifiers: key, isARepeat: false, keyCode: code)
            else { continue }
            if type == .keyDown, window.performKeyEquivalent(with: event) { continue }
            window.sendEvent(event)
        }
    }

    /// A real mouse click at a point in window coordinates (origin bottom left).
    private static func click(_ window: NSWindow, at point: CGPoint) {
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            guard let event = NSEvent.mouseEvent(with: type, location: point, modifierFlags: [], timestamp: 0,
                                                 windowNumber: window.windowNumber, context: nil, eventNumber: 0,
                                                 clickCount: 1, pressure: 1) else { continue }
            window.sendEvent(event)
            pump(0.02)
        }
    }

    // MARK: Menu bar glyph

    private static func captureIcon(to directory: URL) {
        for (name, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
            let strip = NSView(frame: CGRect(x: 0, y: 0, width: 120, height: 24))
            strip.wantsLayer = true
            strip.appearance = NSAppearance(named: appearance)
            strip.layer?.backgroundColor = (name == "light" ? NSColor(white: 0.93, alpha: 1)
                                                            : NSColor(white: 0.16, alpha: 1)).cgColor
            for (offset, symbol) in [(10.0, "wifi"), (40.0, nil), (70.0, "battery.75percent")] {
                let imageView = NSImageView(frame: CGRect(x: offset, y: 3, width: 18, height: 18))
                imageView.image = symbol.flatMap { NSImage(systemSymbolName: $0, accessibilityDescription: nil) }
                    ?? MenuBarIcon.image
                imageView.contentTintColor = name == "light" ? .black : .white
                strip.addSubview(imageView)
            }
            save(strip, "menubar-icon-\(name)", to: directory)
        }
    }

    // MARK: Helpers

    private static func pump(_ seconds: TimeInterval) {
        RunLoop.current.run(until: Date().addingTimeInterval(seconds))
    }

    private static func save(_ view: NSView, _ name: String, to directory: URL) {
        view.layoutSubtreeIfNeeded()
        guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: rep)
        guard let png = rep.representation(using: .png, properties: [:]) else { return }
        try? png.write(to: directory.appendingPathComponent("\(name).png"))
    }
}
#endif
