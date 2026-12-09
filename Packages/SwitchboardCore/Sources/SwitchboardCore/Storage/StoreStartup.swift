import Foundation

/// How the app treats its store for the whole session, decided once at launch.
public enum StoreStartup: Equatable, Sendable {
    /// `modes.json` loaded: save and prune as normal.
    case loaded(ModeLibrary)
    /// No file yet: build Home and save it.
    case firstLaunch
    /// The file was unusable and was moved aside: start fresh and save.
    case recovered(movedTo: URL)
    /// Any other failure (permissions, I/O, the move aside failed): run on an in-memory Home and never write.
    case readOnly

    public static func load(from store: ModeStore) -> StoreStartup {
        do {
            if let library = try store.load() { return .loaded(library) }
            return .firstLaunch
        } catch ModeStoreError.unreadable(let movedTo) {
            return .recovered(movedTo: movedTo)
        } catch {
            return .readOnly
        }
    }

    public var library: ModeLibrary? {
        if case .loaded(let library) = self { library } else { nil }
    }

    /// False only for `.readOnly`: nothing is written to `modes.json` this session.
    public var savesChanges: Bool { self != .readOnly }

    /// After any failed load, wallpaper copies are never deleted this session.
    public var prunesWallpapers: Bool {
        switch self {
        case .loaded, .firstLaunch: true
        case .recovered, .readOnly: false
        }
    }
}
