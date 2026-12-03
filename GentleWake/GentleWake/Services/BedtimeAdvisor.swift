import Foundation
import UserNotifications

/// Waking up at the *end* of a ~90 minute sleep cycle (light sleep) feels far
/// better than being pulled out of deep sleep. Working backwards from your
/// wake-up time gives bedtimes that line up with whole cycles.
enum BedtimeAdvisor {
    static let cycleMinutes = 90
    static let fallAsleepMinutes = 15
    static let windDownLeadMinutes = 30
    private static let windDownID = "gentlewake.winddown"

    /// Minutes after midnight you should be in bed for `cycles` full cycles.
    static func bedtimeMinutes(wakeHour: Int, wakeMinute: Int, cycles: Int) -> Int {
        let wake = wakeHour * 60 + wakeMinute
        let bed = wake - cycles * cycleMinutes - fallAsleepMinutes
        return ((bed % 1440) + 1440) % 1440
    }

    static func text(forMinutes minutes: Int) -> String {
        WakeStore.timeText(hour: minutes / 60, minute: minutes % 60)
    }

    static func sleepText(cycles: Int) -> String {
        let total = cycles * cycleMinutes
        let h = total / 60, m = total % 60
        return m == 0 ? "\(h)h sleep" : "\(h)h \(m)m sleep"
    }

    /// Daily reminder 30 minutes before bedtime. Returns false if notifications are not allowed.
    static func scheduleWindDown(bedtimeMinutes: Int, cycles: Int) async -> Bool {
        let center = UNUserNotificationCenter.current()
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        guard granted else { return false }

        let reminder = ((bedtimeMinutes - windDownLeadMinutes) % 1440 + 1440) % 1440
        let content = UNMutableNotificationContent()
        content.title = "🌙 Time to wind down"
        content.body = "Bed at \(text(forMinutes: bedtimeMinutes)) gives you \(cycles) full sleep cycles. Dim the lights, write tomorrow's little reason to get up, and start Nightstand mode."
        content.sound = .default

        var when = DateComponents()
        when.hour = reminder / 60
        when.minute = reminder % 60
        let trigger = UNCalendarNotificationTrigger(dateMatching: when, repeats: true)

        center.removePendingNotificationRequests(withIdentifiers: [windDownID])
        do {
            try await center.add(UNNotificationRequest(identifier: windDownID, content: content, trigger: trigger))
            return true
        } catch {
            return false
        }
    }

    static func cancelWindDown() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [windDownID])
    }
}
