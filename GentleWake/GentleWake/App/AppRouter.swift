import Foundation
import Observation

@Observable
@MainActor
final class AppRouter {
    static let shared = AppRouter()

    enum Screen: Equatable {
        case home, nightstand, morning
    }

    var screen: Screen = {
        switch DemoMode.value {
        case "night", "sunrise", "wake", "live": return .nightstand
        case "morning": return .morning
        default: return .home
        }
    }()

    /// Set by the alarm's "I'm awake" button (an App Intent) so the app opens
    /// straight into the morning ritual instead of the settings screen.
    nonisolated static let pendingMorningKey = "pendingMorning"

    func consumePendingMorning() {
        let defaults = UserDefaults.standard
        if defaults.bool(forKey: Self.pendingMorningKey) {
            defaults.set(false, forKey: Self.pendingMorningKey)
            screen = .morning
        }
    }
}
