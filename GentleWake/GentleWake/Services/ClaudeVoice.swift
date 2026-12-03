import AVFoundation
import Observation

/// Claude talks you awake in a calm, natural voice about every 45 seconds
/// until you hold "I'm awake". The volume never rises; each message is just
/// a little more encouraging, never impatient.
@Observable
@MainActor
final class ClaudeVoice {
    static let shared = ClaudeVoice()

    /// The message currently being spoken, shown as text on the wake-up screen.
    private(set) var currentLine: String?

    private let synth = AVSpeechSynthesizer()
    @ObservationIgnored private var wakeTask: Task<Void, Never>?

    var isWaking: Bool { wakeTask != nil }

    nonisolated static let voiceIdentifierKey = "voiceIdentifier"
    static let repeatInterval: Duration = .seconds(45)

    // MARK: Voice choice

    /// All English voices, most natural first (Premium → Enhanced → Standard, female first).
    static var englishVoices: [AVSpeechSynthesisVoice] {
        AVSpeechSynthesisVoice.speechVoices()
            .filter {
                $0.language.hasPrefix("en")
                    && !$0.voiceTraits.contains(.isNoveltyVoice)
                    && !$0.voiceTraits.contains(.isPersonalVoice)
            }
            .sorted { score($0) > score($1) }
    }

    private static func score(_ voice: AVSpeechSynthesisVoice) -> Int {
        let preferred = ["Zoe", "Ava", "Allison", "Serena", "Kate", "Susan", "Samantha", "Karen", "Moira", "Tessa", "Nicky"]
        var s = 0
        switch voice.quality {
        case .premium: s += 300
        case .enhanced: s += 200
        default: break
        }
        if voice.gender == .female { s += 100 }
        if let i = preferred.firstIndex(where: { voice.name.hasPrefix($0) }) { s += 50 - i }
        if voice.language == "en-US" || voice.language == "en-GB" { s += 3 }
        return s
    }

    /// The chosen voice (kept the same every morning), or the best available one.
    static var voice: AVSpeechSynthesisVoice? {
        if let id = UserDefaults.standard.string(forKey: voiceIdentifierKey), !id.isEmpty,
           let chosen = AVSpeechSynthesisVoice(identifier: id) {
            return chosen
        }
        return englishVoices.first
    }

    static func describe(_ voice: AVSpeechSynthesisVoice?) -> String {
        guard let voice else { return "No English voice found" }
        let quality: String
        switch voice.quality {
        case .premium: quality = "Premium"
        case .enhanced: quality = "Enhanced"
        default: quality = "Standard"
        }
        return "\(voice.name) · \(quality)"
    }

    static var hasNaturalVoice: Bool {
        guard let voice else { return false }
        return voice.quality == .premium || voice.quality == .enhanced
    }

    // MARK: Speaking

    /// Speaks one message. Anything already being said is stopped first, so
    /// messages never overlap or pile up. Sentences get a short pause between them.
    func say(_ text: String, volume: Float = 0.9) {
        if synth.isSpeaking { synth.stopSpeaking(at: .immediate) }
        let voice = Self.voice
        for sentence in Self.sentences(in: text) {
            let utterance = AVSpeechUtterance(string: sentence)
            utterance.voice = voice
            utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.86
            utterance.pitchMultiplier = 1.0
            utterance.volume = volume
            utterance.postUtteranceDelay = 0.55
            synth.speak(utterance)
        }
    }

    private func sayAndWait(_ text: String) async {
        currentLine = text
        SoundEngine.shared.setDucked(true)
        say(text)
        try? await Task.sleep(for: .milliseconds(500))
        while synth.isSpeaking && !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(250))
        }
        SoundEngine.shared.setDucked(false)
    }

    func startWaking(intention: String) {
        guard wakeTask == nil else { return }
        wakeTask = Task { [weak self] in
            var n = 0
            while !Task.isCancelled {
                guard let self else { return }
                await self.sayAndWait(Self.line(n, intention: intention))
                try? await Task.sleep(for: Self.repeatInterval)
                n += 1
            }
        }
    }

    /// Stops the repetitions immediately. Optionally ends with one short, warm line.
    func stopWaking(sayGoodMorning: Bool) {
        wakeTask?.cancel()
        wakeTask = nil
        synth.stopSpeaking(at: .immediate)
        SoundEngine.shared.setDucked(false)
        currentLine = nil
        if sayGoodMorning {
            say([
                "There you are. Good morning.",
                "Good morning. I'm glad you're up.",
                "Lovely. Let's begin gently.",
            ].randomElement() ?? "Good morning.")
        }
    }

    func stopAll() {
        wakeTask?.cancel()
        wakeTask = nil
        synth.stopSpeaking(at: .immediate)
        SoundEngine.shared.setDucked(false)
        currentLine = nil
    }

    /// Shows a line on screen without speaking it (screenshot demo mode).
    func showPreviewLine(_ line: String) {
        currentLine = line
    }

    // MARK: What Claude says

    static func line(_ n: Int, intention: String, now: Date = .now) -> String {
        let time = now.formatted(date: .omitted, time: .shortened)
        // "Coffee with Sam." → "Coffee with Sam", so it reads naturally mid-sentence.
        let note = intention
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: ".!?,;: "))

        if n == 0 {
            if note.isEmpty {
                return "Good morning. It's \(time). It's Claude. You didn't leave yourself a note last night, and that's okay. Today is a fresh start. Let's begin gently."
            }
            return "Good morning. It's \(time). It's Claude. You said last night: \(note). Let's make today a good one. Take a breath, and sit up whenever you're ready."
        }

        // Each stage has variations so it never sounds like one recording on repeat.
        let stages: [[String]] = [
            [
                "Hey, good morning. I'm still here. Let's start with one little thing. Sit yourself up, and take a nice, slow breath.",
                "Good morning. I'm right here with you. One little thing first. Sit up, and breathe in slowly.",
            ],
            [
                "You're doing fine. Let's bring those feet onto the floor. You don't have to figure out your entire day right now. Just start here.",
                "No rush at all. Let's find the floor with your feet. The rest of the day can wait. Just this one step.",
            ],
            [
                "Come on, let's welcome the morning. Sit up, get comfortable, and let's get some water. You've got this.",
                note.isEmpty
                    ? "Let's say hello to the morning. Sit up, stretch a little, and let's get some water. You've got this."
                    : "Remember, \(note) is waiting for you. Sit up, stretch a little, and let's get some water.",
            ],
            [
                "Good morning again. Let's make that first little move. Once you're sitting up, we're already getting somewhere.",
                "Still here, still with you. Just that first little move. Once you're sitting up, the hardest part is done.",
            ],
        ]

        let index = n - 1
        if index < stages.count { return stages[index][0] }

        // After the first round, gently rotate through the later stages and their variations.
        let k = index - stages.count
        let stage = stages[1 + k % (stages.count - 1)]
        return stage[(k / (stages.count - 1) + 1) % stage.count]
    }

    private static func sentences(in text: String) -> [String] {
        var result: [String] = []
        var current = ""
        for character in text {
            current.append(character)
            if character == "." || character == "?" || character == "!" {
                let sentence = current.trimmingCharacters(in: .whitespaces)
                if !sentence.isEmpty { result.append(sentence) }
                current = ""
            }
        }
        let rest = current.trimmingCharacters(in: .whitespaces)
        if !rest.isEmpty { result.append(rest) }
        return result
    }
}
