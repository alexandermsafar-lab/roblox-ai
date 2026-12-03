import ActivityKit
import AlarmKit
import SwiftUI

/// No extra data is needed on the alarm itself.
struct WakeMetadata: AlarmMetadata {}

/// The safety net. AlarmKit alarms ring like the built-in Clock app: on the
/// lock screen, through Silent mode and Focus, even if GentleWake was closed
/// or the phone restarted. Nightstand mode does the gentle sunrise *before*
/// this; this guarantees you're never late.
@MainActor
enum AlarmScheduler {
    static func requestAuthorization() async -> Bool {
        do {
            let state = try await AlarmManager.shared.requestAuthorization()
            return state == .authorized
        } catch {
            return false
        }
    }

    /// Schedules a repeating alarm and returns its id. Any previous alarm is cancelled first.
    static func schedule(hour: Int, minute: Int, weekdays: Set<Int>, replacing oldID: UUID?) async throws -> UUID {
        if let oldID {
            try? AlarmManager.shared.cancel(id: oldID)
        }

        let days = weekdays.sorted().compactMap(localeWeekday(from:))
        let schedule = Alarm.Schedule.relative(.init(
            time: .init(hour: hour, minute: minute),
            repeats: days.isEmpty ? .never : .weekly(days)
        ))

        let alert = AlarmPresentation.Alert(
            title: "Good morning ☀️ Take your time.",
            stopButton: AlarmButton(text: "I'm awake", textColor: .white, systemImageName: "sun.max.fill")
        )

        let attributes = AlarmAttributes<WakeMetadata>(
            presentation: AlarmPresentation(alert: alert),
            tintColor: .orange
        )

        let configuration = AlarmManager.AlarmConfiguration<WakeMetadata>.alarm(
            schedule: schedule,
            attributes: attributes,
            stopIntent: OpenMorningIntent(),
            sound: .named("gentle_wake.wav")
        )

        let id = UUID()
        _ = try await AlarmManager.shared.schedule(id: id, configuration: configuration)
        return id
    }

    private static func localeWeekday(from calendarWeekday: Int) -> Locale.Weekday? {
        switch calendarWeekday {
        case 1: .sunday
        case 2: .monday
        case 3: .tuesday
        case 4: .wednesday
        case 5: .thursday
        case 6: .friday
        case 7: .saturday
        default: nil
        }
    }
}
