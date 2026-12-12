import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    /// Built on first use. In a snapshot run this is the preview model, so the real Mac is never read or touched.
    lazy var model: AppModel = {
        #if DEBUG
        if Self.snapshotDirectory != nil || Self.motionDirectory != nil { return AppModel.preview() }
        #endif
        return AppModel()
    }()
    lazy var windows = WindowManager(model: model)

    func applicationDidFinishLaunching(_ notification: Notification) {
        #if DEBUG
        if let directory = Self.snapshotDirectory {
            SnapshotRenderer.renderAll(to: directory)
            exit(0)
        }
        if let directory = Self.motionDirectory {
            MotionCapture.run(to: directory)
            exit(0)
        }
        // Shows this run in the Dock and app switcher so UI tools can find it. Real launches stay menu-bar only.
        if CommandLine.arguments.contains("--debug-regular") { NSApp.setActivationPolicy(.regular) }
        if CommandLine.arguments.contains("--debug-open-editor") { windows.showEditor(selecting: nil) }
        #endif
        if model.needsOnboarding { windows.showOnboarding() }
    }

    #if DEBUG
    /// The value after `--render-snapshots`, if present.
    private static var snapshotDirectory: URL? {
        let arguments = CommandLine.arguments
        guard let flag = arguments.firstIndex(of: "--render-snapshots"), flag + 1 < arguments.count else { return nil }
        return URL(fileURLWithPath: arguments[flag + 1], isDirectory: true)
    }

    /// The value after `--capture-motion`, if present.
    private static var motionDirectory: URL? {
        let arguments = CommandLine.arguments
        guard let flag = arguments.firstIndex(of: "--capture-motion"), flag + 1 < arguments.count else { return nil }
        return URL(fileURLWithPath: arguments[flag + 1], isDirectory: true)
    }
    #endif
}
