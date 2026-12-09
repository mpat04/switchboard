import Foundation

extension ModeLibrary {
    /// Always appended as a non-Home mode; the library keeps exactly one Home.
    public mutating func add(_ mode: Mode) {
        var added = mode
        added.isHome = false
        modes.append(added)
    }

    /// Replaces the mode with the same id. Unknown ids are ignored; `isHome` never changes.
    public mutating func update(_ mode: Mode) {
        guard let index = modes.firstIndex(where: { $0.id == mode.id }) else { return }
        var updated = mode
        updated.isHome = modes[index].isHome
        modes[index] = updated
    }

    /// Home and unknown ids are refused. Removing the active mode makes Home active.
    @discardableResult
    public mutating func remove(_ id: UUID) -> Bool {
        guard let index = modes.firstIndex(where: { $0.id == id }), !modes[index].isHome else { return false }
        modes.remove(at: index)
        if activeModeID == id { activeModeID = home.id }
        return true
    }

    public var referencedWallpapers: Set<URL> {
        Set(modes.compactMap(\.wallpaperURL))
    }
}
