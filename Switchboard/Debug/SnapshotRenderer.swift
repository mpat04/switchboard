#if DEBUG
import AppKit
import SwiftUI

/// Renders registered views to PNGs (light and dark) so UI can be checked without clicking through the app.
enum SnapshotRenderer {
    private struct Entry {
        let name: String
        let size: CGSize
        let view: @MainActor (AppModel) -> AnyView
    }

    private static var entries: [Entry] = []

    static func register(_ name: String, size: CGSize, _ view: @escaping @MainActor (AppModel) -> AnyView) {
        entries.append(Entry(name: name, size: size, view: view))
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
