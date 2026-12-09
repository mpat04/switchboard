import Foundation

enum SystemError: LocalizedError {
    case dockWriteFailed
    case appNotFound(String)
    case wallpaperFileMissing(URL)
    case appleScript(String)

    var errorDescription: String? {
        switch self {
        case .dockWriteFailed: "Couldn't save the Dock's settings."
        case .appNotFound(let id): "Couldn't find the app \(id)."
        case .wallpaperFileMissing(let url): "The wallpaper file \(url.lastPathComponent) is missing."
        case .appleScript(let message): "Couldn't change the appearance: \(message)"
        }
    }
}
