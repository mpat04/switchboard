#if DEBUG
import AppKit
import SwiftUI
import SwitchboardCore

/// Renders registered views to PNGs (light and dark) so UI can be checked without clicking through the app.
enum SnapshotRenderer {
    private struct Entry {
        let name: String
        let size: CGSize
        let native: Bool
        let view: @MainActor (AppModel) -> AnyView
    }

    private static var entries: [Entry] = []

    static func register(_ name: String, size: CGSize, native: Bool = false,
                         _ view: @escaping @MainActor (AppModel) -> AnyView) {
        entries.append(Entry(name: name, size: size, native: native, view: view))
    }

    /// Every task that adds UI registers its views here.
    private static func registerBuiltIns() {
        register("menu-panel", size: CGSize(width: 300, height: 360)) { _ in AnyView(MenuPanel()) }
        register("guard-banner", size: GuardBannerLayout.panelSize) { _ in
            let state = GuardBannerState()
            state.isShown = true
            return AnyView(GuardBannerView(appName: "Messages", modeName: "Work",
                                           appIcon: NSImage(named: NSImage.applicationIconName) ?? NSImage(),
                                           state: state, onHide: {}, onAllow: {})
                .environment(\.guardBannerUsesGlass, false))
        }
        register("editor-home", size: CGSize(width: 900, height: 640), native: true) { model in
            AnyView(EditorView(initialSelection: model.library.home.id))
        }
        register("editor-custom", size: CGSize(width: 900, height: 640), native: true) { model in
            AnyView(EditorView(initialSelection: model.library.modes.first { $0.name == "Work" }?.id))
        }
        register("editor-custom-tall", size: CGSize(width: 900, height: 1100), native: true) { model in
            AnyView(EditorView(initialSelection: model.library.modes.first { $0.name == "Work" }?.id))
        }
        for step in OnboardingStep.allCases {
            register("onboarding-\(step.rawValue + 1)", size: CGSize(width: 560, height: 460)) { _ in
                AnyView(OnboardingView(initialStep: step))
            }
        }
    }

    /// AppKit-backed controls (forms, split views) don't draw in ImageRenderer, so draw them from an offscreen window.
    private static func renderNative<V: View>(_ content: V, entry: Entry, variant: String,
                                              appearance: NSAppearance.Name, to directory: URL) {
        let hosting = NSHostingView(rootView: content)
        let window = NSWindow(contentRect: CGRect(origin: .zero, size: entry.size), styleMask: [.titled],
                              backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: appearance)
        window.contentView = hosting
        window.layoutIfNeeded()
        hosting.layoutSubtreeIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.4))
        guard let rep = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) else { return }
        hosting.cacheDisplay(in: hosting.bounds, to: rep)
        guard let png = rep.representation(using: .png, properties: [:]) else { return }
        try? png.write(to: directory.appendingPathComponent("\(entry.name)-\(variant).png"))
    }

    static func renderAll(to directory: URL) {
        entries = []
        registerBuiltIns()
        let model = AppModel.preview()
        let windows = WindowManager(model: model)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let variants: [(suffix: String, scheme: ColorScheme, appearance: NSAppearance.Name)] = [
            ("light", .light, .aqua), ("dark", .dark, .darkAqua),
        ]
        for entry in entries {
            for variant in variants {
                NSAppearance(named: variant.appearance)?.performAsCurrentDrawingAppearance {
                    // ImageRenderer ignores the asset-catalog accent and drawing appearance, so resolve both here.
                    let background = Color(cgColor: NSColor.windowBackgroundColor.cgColor)
                    let content = entry.view(model)
                        .environment(model)
                        .environment(windows)
                        .environment(\.colorScheme, variant.scheme)
                        .accentColor(Color(nsColor: NSColor(named: "AccentColor") ?? .controlAccentColor))
                        .frame(width: entry.size.width, height: entry.size.height, alignment: .top)
                        .background(background)
                    if entry.native {
                        renderNative(content, entry: entry, variant: variant.suffix, appearance: variant.appearance,
                                     to: directory)
                        return
                    }
                    let renderer = ImageRenderer(content: content)
                    renderer.scale = 2
                    guard let image = renderer.cgImage,
                          let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
                    else { return }
                    try? png.write(to: directory.appendingPathComponent("\(entry.name)-\(variant.suffix).png"))
                }
            }
        }
    }
}
#endif
