import AppKit

/// The menu bar glyph: three slider tracks with knobs, drawn as a template image.
enum MenuBarIcon {
    static let image: NSImage = {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            NSColor.black.setFill()
            let tracks: [(y: CGFloat, knob: CGFloat)] = [(13.5, 0.28), (9, 0.68), (4.5, 0.44)]
            let left: CGFloat = 2, right: CGFloat = 16, radius: CGFloat = 2.5, gap: CGFloat = 1, line: CGFloat = 1.5
            for track in tracks {
                let knobX = left + (right - left) * track.knob
                let segments = [(left, knobX - radius - gap), (knobX + radius + gap, right)]
                for (from, to) in segments where to > from {
                    NSBezierPath(roundedRect: NSRect(x: from, y: track.y - line / 2, width: to - from, height: line),
                                 xRadius: line / 2, yRadius: line / 2).fill()
                }
                NSBezierPath(ovalIn: NSRect(x: knobX - radius, y: track.y - radius,
                                            width: radius * 2, height: radius * 2)).fill()
            }
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Switchboard"
        return image
    }()
}
