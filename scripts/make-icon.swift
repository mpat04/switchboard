// Renders Switchboard's app icon into Switchboard/Assets.xcassets/AppIcon.appiconset.
// Usage: swift scripts/make-icon.swift [preview.png]
//
// Design: a graphite squircle with three slider tracks (a tiny "switchboard"); the middle
// knob is the teal accent, standing for the active mode. Follows the macOS icon grid:
// 1024 canvas, 824 body, soft drop shadow.
import AppKit

let accent = NSColor(srgbRed: 0.18, green: 0.83, blue: 0.75, alpha: 1)       // #2DD4BF

func render(size: Int) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let ctx = NSGraphicsContext.current!.cgContext
    let s = CGFloat(size) / 1024
    ctx.scaleBy(x: s, y: s)

    let body = CGRect(x: 100, y: 100, width: 824, height: 824)
    let squircle = NSBezierPath(roundedRect: body, xRadius: 185, yRadius: 185)

    // Drop shadow
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.35)
    // Shadow metrics are in device pixels and ignore the CTM, so scale them with the canvas.
    shadow.shadowOffset = NSSize(width: 0, height: -12 * s)
    shadow.shadowBlurRadius = 28 * s
    shadow.set()
    NSColor(white: 0.12, alpha: 1).setFill()
    squircle.fill()
    NSGraphicsContext.restoreGraphicsState()

    // Graphite gradient body
    NSGraphicsContext.saveGraphicsState()
    squircle.addClip()
    NSGradient(colors: [NSColor(srgbRed: 0.24, green: 0.26, blue: 0.30, alpha: 1),
                        NSColor(srgbRed: 0.10, green: 0.11, blue: 0.13, alpha: 1)])!
        .draw(in: body, angle: -90)
    // Soft top sheen
    NSGradient(colors: [NSColor.white.withAlphaComponent(0.10), NSColor.white.withAlphaComponent(0)])!
        .draw(in: CGRect(x: body.minX, y: body.midY, width: body.width, height: body.height / 2), angle: -90)
    NSGraphicsContext.restoreGraphicsState()

    // Hairline edge
    NSColor.white.withAlphaComponent(0.08).setStroke()
    let edge = NSBezierPath(roundedRect: body.insetBy(dx: 2, dy: 2), xRadius: 183, yRadius: 183)
    edge.lineWidth = 4
    edge.stroke()

    // Three slider tracks with knobs
    let trackLeft: CGFloat = 262, trackRight: CGFloat = 762
    let rows: [(y: CGFloat, knob: CGFloat, color: NSColor)] = [
        (672, 0.28, NSColor(white: 0.93, alpha: 1)),
        (512, 0.68, accent),
        (352, 0.44, NSColor(white: 0.93, alpha: 1)),
    ]
    for row in rows {
        let knobX = trackLeft + (trackRight - trackLeft) * row.knob
        let track = NSBezierPath(roundedRect: CGRect(x: trackLeft, y: row.y - 13, width: trackRight - trackLeft, height: 26),
                                 xRadius: 13, yRadius: 13)
        NSColor.white.withAlphaComponent(0.22).setFill()
        track.fill()
        // Filled part up to the knob
        NSGraphicsContext.saveGraphicsState()
        track.addClip()
        row.color.withAlphaComponent(row.color == accent ? 0.55 : 0.35).setFill()
        CGRect(x: trackLeft, y: row.y - 13, width: knobX - trackLeft, height: 26).fill()
        NSGraphicsContext.restoreGraphicsState()
        // Knob
        NSGraphicsContext.saveGraphicsState()
        let knobShadow = NSShadow()
        knobShadow.shadowColor = NSColor.black.withAlphaComponent(0.45)
        knobShadow.shadowOffset = NSSize(width: 0, height: -6 * s)
        knobShadow.shadowBlurRadius = 14 * s
        knobShadow.set()
        row.color.setFill()
        NSBezierPath(ovalIn: CGRect(x: knobX - 54, y: row.y - 54, width: 108, height: 108)).fill()
        NSGraphicsContext.restoreGraphicsState()
    }

    NSGraphicsContext.restoreGraphicsState()
    return rep
}

// ICON_OUT renders somewhere else first, to compare before replacing the real icon set.
let iconset = URL(fileURLWithPath: ProcessInfo.processInfo.environment["ICON_OUT"]
    ?? "Switchboard/Assets.xcassets/AppIcon.appiconset")
var images: [[String: String]] = []
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = points * scale
        let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
        try render(size: pixels).representation(using: .png, properties: [:])!
            .write(to: iconset.appendingPathComponent(name))
        images.append(["idiom": "mac", "scale": "\(scale)x", "size": "\(points)x\(points)", "filename": name])
    }
}
let contents: [String: Any] = ["images": images, "info": ["author": "xcode", "version": 1]]
try JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
    .write(to: iconset.appendingPathComponent("Contents.json"))

if CommandLine.arguments.count > 1 {
    try render(size: 1024).representation(using: .png, properties: [:])!
        .write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
}
print("wrote \(images.count) icon sizes")
