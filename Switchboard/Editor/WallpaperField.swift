import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Wallpaper row for a mode: thumbnail, Choose…, Clear and a caption.
struct WallpaperField: View {
    let url: URL?
    let isHome: Bool
    let onChoose: (URL) -> Void
    let onClear: () -> Void

    @State private var thumbnail: NSImage?

    private var fileExists: Bool { url.map { FileManager.default.fileExists(atPath: $0.path) } ?? false }

    var body: some View {
        LabeledContent("Wallpaper") {
            VStack(alignment: .trailing, spacing: Theme.Spacing.sm) {
                HStack(spacing: Theme.Spacing.md) {
                    thumbnailView
                    Button("Choose…", action: choose)
                    if url != nil { Button("Clear", action: onClear) }
                }
                if !caption.isEmpty {
                    Text(caption)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.trailing)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .task(id: url) { thumbnail = await Self.loadThumbnail(url) }
    }

    private var caption: String {
        if url == nil {
            return isHome ? "Choose a wallpaper for Home."
                : "No wallpaper — switching here leaves the wallpaper as it is."
        }
        return fileExists ? "" : "File missing"
    }

    private var thumbnailView: some View {
        ZStack {
            Rectangle().fill(Color(nsColor: .quaternarySystemFill))
            if let thumbnail {
                Image(nsImage: thumbnail).resizable().scaledToFill()
            } else {
                Image(systemName: url == nil ? "photo" : "exclamationmark.triangle")
                    .foregroundStyle(.tertiary)
            }
        }
        .frame(width: 96, height: 60)
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous)
            .strokeBorder(Color(nsColor: .separatorColor), lineWidth: 1))
        .accessibilityLabel(url == nil ? "No wallpaper" : "Wallpaper preview")
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.prompt = "Choose"
        if panel.runModal() == .OK, let picked = panel.url { onChoose(picked) }
    }

    nonisolated private static func loadThumbnail(_ url: URL?) async -> NSImage? {
        guard let url else { return nil }
        return await Task.detached(priority: .utility) { () -> NSImage? in
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 256,
            ]
            guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
            return NSImage(cgImage: image, size: .zero)
        }.value
    }
}
