import Foundation

/// The five screens of the welcome tour, with their copy.
enum OnboardingStep: Int, CaseIterable {
    case welcome, home, appearance, firstMode, done

    var title: String {
        switch self {
        case .welcome: "Welcome to Switchboard"
        case .home: "This is Home"
        case .appearance: "Light and dark"
        case .firstMode: "Make your first mode"
        case .done: "You're all set"
        }
    }

    var body: String {
        switch self {
        case .welcome: "Switch your whole Mac between modes — Dock, open apps, wallpaper and light or dark — in one click."
        case .home: "We saved your current setup as Home. You can always switch back to it."
        case .appearance: "Switchboard switches appearance through System Events. macOS asks for permission once."
        case .firstMode: "Give it a name and a symbol. You'll add apps and a hotkey in the editor."
        case .done: "Switchboard lives in your menu bar. Click it to switch modes, or press a mode's hotkey."
        }
    }

    var primaryTitle: String {
        switch self {
        case .welcome: "Get Started"
        case .home, .appearance: "Continue"
        case .firstMode: "Create Mode"
        case .done: "Done"
        }
    }

    var next: OnboardingStep? { OnboardingStep(rawValue: rawValue + 1) }
    var previous: OnboardingStep? { OnboardingStep(rawValue: rawValue - 1) }
}
