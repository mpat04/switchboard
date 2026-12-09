import Foundation

/// Runs AppleScript off the main thread. The first call can block on the macOS Automation prompt,
/// so the script is created and executed on one background thread and the UI stays live.
enum AppleScriptRunner {
    /// Returns nil on success, or the AppleScript error message.
    nonisolated static func run(_ source: String) async -> String? {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                var error: NSDictionary?
                NSAppleScript(source: source)?.executeAndReturnError(&error)
                continuation.resume(returning: error.map { $0[NSAppleScript.errorMessage] as? String ?? "unknown error" })
            }
        }
    }
}
