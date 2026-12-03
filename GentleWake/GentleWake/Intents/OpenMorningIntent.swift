import AppIntents
import Foundation

/// Runs when you tap "I'm awake" on the alarm. It opens GentleWake on the
/// calm morning screen (intention, light, water, breathing) rather than
/// dropping you back onto your lock screen.
struct OpenMorningIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Start my morning"
    static let description = IntentDescription("Opens GentleWake's morning ritual.")
    static let openAppWhenRun: Bool = true

    init() {}

    func perform() async throws -> some IntentResult {
        UserDefaults.standard.set(true, forKey: AppRouter.pendingMorningKey)
        await MainActor.run {
            AppRouter.shared.consumePendingMorning()
        }
        return .result()
    }
}
