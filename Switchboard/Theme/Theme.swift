import SwiftUI

/// Design tokens shared by every view.
enum Theme {
    enum Spacing {
        static let xs: CGFloat = 4
        static let sm: CGFloat = 8
        static let md: CGFloat = 12
        static let lg: CGFloat = 16
        static let xl: CGFloat = 24
        static let xxl: CGFloat = 32
    }

    enum Radius {
        static let row: CGFloat = 8
        static let card: CGFloat = 12
        static let panel: CGFloat = 18
    }

    enum Motion {
        static let quick = Animation.snappy(duration: 0.18)
        static let standard = Animation.smooth(duration: 0.28)
        static let emphasized = Animation.spring(response: 0.38, dampingFraction: 0.86)

        /// Every animation goes through here so Reduce Motion is honoured.
        static func resolve(_ animation: Animation, reduceMotion: Bool) -> Animation {
            reduceMotion ? .easeInOut(duration: 0.15) : animation
        }
    }

    static let modeSymbols = [
        "house.fill", "briefcase.fill", "laptopcomputer", "book.fill", "graduationcap.fill",
        "paintbrush.pointed.fill", "camera.fill", "music.note", "gamecontroller.fill",
        "cup.and.saucer.fill", "leaf.fill", "moon.fill", "sun.max.fill", "figure.run",
        "hammer.fill", "chart.bar.fill",
    ]
}
