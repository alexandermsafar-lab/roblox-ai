import Foundation
import Observation

enum Soundscape: String, CaseIterable, Identifiable, Codable {
    case dawnBirds, warmChimes, ocean, rain

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dawnBirds: "Dawn birds"
        case .warmChimes: "Warm chimes"
        case .ocean: "Ocean swell"
        case .rain: "Soft rain"
        }
    }

    var icon: String {
        switch self {
        case .dawnBirds: "bird.fill"
        case .warmChimes: "bell.fill"
        case .ocean: "water.waves"
        case .rain: "cloud.rain.fill"
        }
    }
}

enum AlarmStatus: Equatable {
    case unknown, scheduling, scheduled, denied
    case failed(String)
}

/// All user settings, persisted in UserDefaults.
@Observable
@MainActor
final class WakeStore {
    static let shared = WakeStore()

    private let defaults = UserDefaults.standard

    // MARK: Alarm
    var wakeHour: Int { didSet { defaults.set(wakeHour, forKey: "wakeHour") } }
    var wakeMinute: Int { didSet { defaults.set(wakeMinute, forKey: "wakeMinute") } }
    /// Calendar weekdays (1 = Sunday … 7 = Saturday).
    var weekdays: Set<Int> { didSet { defaults.set(Array(weekdays), forKey: "weekdays") } }
    var alarmID: UUID? { didSet { defaults.set(alarmID?.uuidString, forKey: "alarmID") } }
    var alarmStatus: AlarmStatus = .unknown

    // MARK: Sunrise
    var sunriseMinutes: Int { didSet { defaults.set(sunriseMinutes, forKey: "sunriseMinutes") } }
    var soundscape: Soundscape { didSet { defaults.set(soundscape.rawValue, forKey: "soundscape") } }
    var maxVolume: Double { didSet { defaults.set(maxVolume, forKey: "maxVolume") } }
    var sleepSoundsEnabled: Bool { didSet { defaults.set(sleepSoundsEnabled, forKey: "sleepSounds") } }
    var voiceEnabled: Bool { didSet { defaults.set(voiceEnabled, forKey: "voiceEnabled") } }
    /// Empty means "automatic: best natural voice available".
    var voiceIdentifier: String { didSet { defaults.set(voiceIdentifier, forKey: ClaudeVoice.voiceIdentifierKey) } }

    // MARK: Evening
    var intention: String { didSet { defaults.set(intention, forKey: "intention") } }
    var sleepCycles: Int { didSet { defaults.set(sleepCycles, forKey: "sleepCycles") } }
    var windDownEnabled: Bool { didSet { defaults.set(windDownEnabled, forKey: "windDown") } }

    // MARK: History
    var wakeLog: [Date] { didSet { defaults.set(wakeLog.map(\.timeIntervalSince1970), forKey: "wakeLog") } }
    /// When you last held "I'm awake" (or stopped the alarm).
    var lastAwake: Date? { didSet { defaults.set(lastAwake?.timeIntervalSince1970, forKey: "lastAwake") } }

    init() {
        let d = UserDefaults.standard
        wakeHour = d.object(forKey: "wakeHour") as? Int ?? 7
        wakeMinute = d.object(forKey: "wakeMinute") as? Int ?? 0
        weekdays = Set(d.array(forKey: "weekdays") as? [Int] ?? Array(1...7))
        alarmID = (d.string(forKey: "alarmID")).flatMap(UUID.init(uuidString:))
        sunriseMinutes = d.object(forKey: "sunriseMinutes") as? Int ?? 30
        soundscape = Soundscape(rawValue: d.string(forKey: "soundscape") ?? "") ?? .dawnBirds
        maxVolume = d.object(forKey: "maxVolume") as? Double ?? 0.6
        sleepSoundsEnabled = d.object(forKey: "sleepSounds") as? Bool ?? true
        voiceEnabled = d.object(forKey: "voiceEnabled") as? Bool ?? true
        voiceIdentifier = d.string(forKey: ClaudeVoice.voiceIdentifierKey) ?? ""
        intention = DemoMode.isActive ? DemoMode.sampleNote : (d.string(forKey: "intention") ?? "")
        sleepCycles = d.object(forKey: "sleepCycles") as? Int ?? 5
        windDownEnabled = d.object(forKey: "windDown") as? Bool ?? false
        wakeLog = (d.array(forKey: "wakeLog") as? [Double] ?? []).map(Date.init(timeIntervalSince1970:))
        lastAwake = (d.object(forKey: "lastAwake") as? Double).map(Date.init(timeIntervalSince1970:))
    }

    // MARK: Derived values

    /// Changes whenever the alarm needs to be re-scheduled.
    var alarmKey: String {
        "\(wakeHour):\(wakeMinute):\(weekdays.sorted())"
    }

    var wakeTimeText: String {
        Self.timeText(hour: wakeHour, minute: wakeMinute)
    }

    /// The next moment the alarm will ring after `date`.
    func nextAlarm(after date: Date = .now) -> Date? {
        let cal = Calendar.current
        let today = cal.startOfDay(for: date)
        for offset in 0..<8 {
            guard let day = cal.date(byAdding: .day, value: offset, to: today),
                  let candidate = cal.date(bySettingHour: wakeHour, minute: wakeMinute, second: 0, of: day)
            else { continue }
            let weekday = cal.component(.weekday, from: candidate)
            if candidate > date && (weekdays.isEmpty || weekdays.contains(weekday)) {
                return candidate
            }
        }
        return nil
    }

    /// Consecutive days (ending today or yesterday) you finished the morning ritual.
    var streak: Int {
        let cal = Calendar.current
        let days = Set(wakeLog.map { cal.startOfDay(for: $0) })
        var day = cal.startOfDay(for: .now)
        if !days.contains(day), let yesterday = cal.date(byAdding: .day, value: -1, to: day) {
            day = yesterday
        }
        var count = 0
        while days.contains(day) {
            count += 1
            guard let previous = cal.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return count
    }

    var wokeUpToday: Bool {
        wakeLog.contains { Calendar.current.isDateInToday($0) }
    }

    func markAwake() {
        lastAwake = .now
    }

    /// If you're already up today and today's alarm is still ahead, the wake-up after today.
    private func nextAlarmSkippingToday() -> Date? {
        let cal = Calendar.current
        let awakeToday = wokeUpToday || (lastAwake.map { cal.isDateInToday($0) } ?? false)
        guard awakeToday, let next = nextAlarm(), cal.isDateInToday(next),
              let tomorrow = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: next))
        else { return nil }
        return nextAlarm(after: tomorrow)
    }

    func logWake() {
        guard !wokeUpToday else { return }
        wakeLog.append(.now)
        if wakeLog.count > 400 { wakeLog.removeFirst(wakeLog.count - 400) }
    }

    // MARK: Side effects

    func syncAlarm() async {
        guard !DemoMode.isActive else { alarmStatus = .scheduled; return }
        alarmStatus = .scheduling
        guard await AlarmScheduler.requestAuthorization() else {
            alarmStatus = .denied
            return
        }
        do {
            if let skipTo = nextAlarmSkippingToday() {
                // Already up today (e.g. woke during the sunrise): don't ring at 7:00
                // anyway. One alarm for the next wake-up; the daily one comes back
                // the next time the app syncs after that.
                alarmID = try await AlarmScheduler.scheduleOnce(at: skipTo, replacing: alarmID)
            } else {
                alarmID = try await AlarmScheduler.schedule(
                    hour: wakeHour,
                    minute: wakeMinute,
                    weekdays: weekdays,
                    replacing: alarmID
                )
            }
            alarmStatus = .scheduled
        } catch {
            alarmStatus = .failed(error.localizedDescription)
        }
    }

    /// While Nightstand mode runs, Claude does the waking, so the AlarmKit alarm
    /// moves to 10 minutes later as a safety net (it won't talk over Claude).
    /// The normal repeating alarm comes back when you leave Nightstand mode.
    func armNightstandBackup(for alarm: Date) async {
        guard !DemoMode.isActive else { return }
        guard voiceEnabled, await AlarmScheduler.requestAuthorization() else { return }
        if let id = try? await AlarmScheduler.scheduleOnce(at: alarm.addingTimeInterval(10 * 60), replacing: alarmID) {
            alarmID = id
        }
    }

    func syncWindDown() async {
        guard !DemoMode.isActive else { return }
        if windDownEnabled {
            let bedtime = BedtimeAdvisor.bedtimeMinutes(wakeHour: wakeHour, wakeMinute: wakeMinute, cycles: sleepCycles)
            let granted = await BedtimeAdvisor.scheduleWindDown(bedtimeMinutes: bedtime, cycles: sleepCycles)
            if !granted { windDownEnabled = false }
        } else {
            BedtimeAdvisor.cancelWindDown()
        }
    }

    nonisolated static func timeText(hour: Int, minute: Int) -> String {
        var comps = DateComponents()
        comps.hour = hour
        comps.minute = minute
        let date = Calendar.current.date(from: comps) ?? .now
        return date.formatted(date: .omitted, time: .shortened)
    }
}
