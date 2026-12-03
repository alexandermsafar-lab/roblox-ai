import Foundation

/// Debug-only screenshot mode, used by CI to capture each screen in the simulator:
///
///     xcrun simctl launch <device> <bundle id> -GWDemo night
///
/// Values: home, settings, night, sunrise, wake, morning, live.
/// It skips permission prompts, alarms and audio. Compiled out of Release builds.
enum DemoMode {
    #if DEBUG
    static let value: String? = UserDefaults.standard.string(forKey: "GWDemo")
    #else
    static let value: String? = nil
    #endif

    static var isActive: Bool { value != nil }
    /// "live" runs the real sound engine and Claude's voice (a crash smoke test).
    static var isLive: Bool { value == "live" }

    static let sampleNote = "Coffee on the balcony with a good book."
    static let sampleLine = "Hey, good morning. I'm still here. Let's start with one little thing. Sit yourself up, and take a nice, slow breath."

    /// Fake alarm time so Nightstand mode shows the requested phase right away.
    static func alarm(sunriseMinutes: Int) -> Date? {
        switch value {
        case "night": return Date.now.addingTimeInterval(3 * 3600)
        case "sunrise": return Date.now.addingTimeInterval(Double(sunriseMinutes) * 60 * 0.3)
        case "wake": return Date.now.addingTimeInterval(-5)
        case "live": return Date.now.addingTimeInterval(20)
        default: return nil
        }
    }
}
