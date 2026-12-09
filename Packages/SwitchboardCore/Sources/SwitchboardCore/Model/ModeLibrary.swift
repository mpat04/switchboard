import Foundation

/// Everything Switchboard persists: all modes plus which one is active.
public struct ModeLibrary: Codable, Equatable, Sendable {
    public static let currentSchema = 1

    public var schemaVersion: Int
    public var activeModeID: UUID
    public var modes: [Mode]

    public init(schemaVersion: Int = ModeLibrary.currentSchema, activeModeID: UUID, modes: [Mode]) {
        self.schemaVersion = schemaVersion
        self.activeModeID = activeModeID
        self.modes = modes
    }

    /// Exactly one Home exists in any library `ModeStore` loads or `HomeSnapshotter` creates.
    public var home: Mode {
        guard let home = modes.first(where: \.isHome) else { preconditionFailure("library has no Home mode") }
        return home
    }

    public var activeMode: Mode {
        modes.first { $0.id == activeModeID } ?? home
    }

    /// Valid means: a schema this build understands and exactly one Home.
    var isValid: Bool {
        schemaVersion == Self.currentSchema && modes.count(where: \.isHome) == 1
    }
}
