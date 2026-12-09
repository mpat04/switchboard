import Foundation

/// Runs AppleScript off the main thread. The first call can block on the macOS Automation prompt,
/// so the script is created and executed on one private serial queue and the UI stays live.
/// Serial, because NSAppleScript is not thread-safe.
enum AppleScriptRunner {
    nonisolated private static let queue = DispatchQueue(label: "Switchboard.AppleScriptRunner",
                                                         qos: .userInitiated)

    /// Returns nil on success, or the AppleScript error message.
    nonisolated static func run(_ source: String) async -> String? {
        await withCheckedContinuation { continuation in
            queue.async {
                guard let script = NSAppleScript(source: source) else {
                    continuation.resume(returning: "the script couldn't be created")
                    return
                }
                var error: NSDictionary?
                script.executeAndReturnError(&error)
                continuation.resume(returning: error.map { $0[NSAppleScript.errorMessage] as? String ?? "unknown error" })
            }
        }
    }
}
