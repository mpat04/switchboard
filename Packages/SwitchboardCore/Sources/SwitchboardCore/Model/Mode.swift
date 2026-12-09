import Foundation

public enum Appearance: String, Codable, Sendable {
    case light, dark
}

/// What happens to running apps that are not part of the active mode.
public enum Strictness: String, Codable, Sendable, CaseIterable {
    case justHide, gentleGuard, quit, strictBlock
}

/// A recorded global shortcut, in Carbon terms (what KeyboardShortcuts uses).
public struct Hotkey: Codable, Equatable, Sendable {
    public var carbonKeyCode: Int
    public var carbonModifiers: Int

    public init(carbonKeyCode: Int, carbonModifiers: Int) {
        self.carbonKeyCode = carbonKeyCode
        self.carbonModifiers = carbonModifiers
    }
}

public struct ModeApp: Codable, Equatable, Identifiable, Sendable {
    public var bundleID: String
    public var name: String
    public var openOnSwitch: Bool
    public var id: String { bundleID }

    public init(bundleID: String, name: String, openOnSwitch: Bool) {
        self.bundleID = bundleID
        self.name = name
        self.openOnSwitch = openOnSwitch
    }
}

public struct Mode: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    /// SF Symbol name; nil means the default for the mode kind.
    public var symbol: String?
    public var isHome: Bool
    /// Dock apps; the array order is the Dock position.
    public var apps: [ModeApp]
    /// A copy inside the wallpaper library, or nil to leave the wallpaper alone.
    public var wallpaperURL: URL?
    public var appearance: Appearance
    public var hotkey: Hotkey?
    public var strictness: Strictness

    public init(id: UUID = UUID(), name: String, symbol: String? = nil, isHome: Bool = false, apps: [ModeApp] = [],
                wallpaperURL: URL? = nil, appearance: Appearance, hotkey: Hotkey? = nil,
                strictness: Strictness) {
        self.id = id
        self.name = name
        self.symbol = symbol
        self.isHome = isHome
        self.apps = apps
        self.wallpaperURL = wallpaperURL
        self.appearance = appearance
        self.hotkey = hotkey
        self.strictness = strictness
    }

    public var displaySymbol: String {
        symbol ?? (isHome ? "house.fill" : "circle.grid.2x2.fill")
    }

    public static func newCustom(name: String) -> Mode {
        Mode(name: name, appearance: .light, strictness: .gentleGuard)
    }
}
