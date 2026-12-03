import AVFoundation

/// Claude talks you awake in a calm female voice, every 30–50 seconds,
/// until you hold "I'm awake". Never louder, never harsher, just a little
/// more encouraging each time.
@MainActor
final class ClaudeVoice {
    static let shared = ClaudeVoice()

    private let synth = AVSpeechSynthesizer()
    private var wakeTask: Task<Void, Never>?

    var isWaking: Bool { wakeTask != nil }

    // MARK: Voice choice

    /// The most natural English female voice installed. Premium and Enhanced
    /// voices sound human; the built-in Compact ones sound robotic.
    static var bestVoice: AVSpeechSynthesisVoice? {
        let preferred = ["Zoe", "Ava", "Allison", "Serena", "Kate", "Susan", "Samantha", "Karen", "Moira", "Tessa", "Nicky"]
        let candidates = AVSpeechSynthesisVoice.speechVoices().filter {
            $0.language.hasPrefix("en")
                && !$0.voiceTraits.contains(.isNoveltyVoice)
                && !$0.voiceTraits.contains(.isPersonalVoice)
        }
        func score(_ voice: AVSpeechSynthesisVoice) -> Int {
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
        return candidates.max { score($0) < score($1) }
    }

    static var voiceDescription: String {
        guard let voice = bestVoice else { return "No English voice found" }
        let quality: String
        switch voice.quality {
        case .premium: quality = "Premium"
        case .enhanced: quality = "Enhanced"
        default: quality = "Standard"
        }
        return "\(voice.name) · \(quality)"
    }

    static var hasNaturalVoice: Bool {
        guard let voice = bestVoice else { return false }
        return voice.quality == .premium || voice.quality == .enhanced
    }

    // MARK: Speaking

    func say(_ text: String, volume: Float = 0.9) {
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = Self.bestVoice
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.86
        utterance.pitchMultiplier = 1.0
        utterance.volume = volume
        utterance.preUtteranceDelay = 0.2
        utterance.postUtteranceDelay = 0.2
        synth.speak(utterance)
    }

    private func sayAndWait(_ text: String) async {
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
                let gap = max(30, 50 - n * 3)
                try? await Task.sleep(for: .seconds(gap))
                n += 1
            }
        }
    }

    func stopWaking(sayGoodMorning: Bool) {
        wakeTask?.cancel()
        wakeTask = nil
        synth.stopSpeaking(at: .word)
        SoundEngine.shared.setDucked(false)
        if sayGoodMorning {
            say([
                "There you are. Good morning. I'm really glad you're up.",
                "Good morning. You did it. Let's take the next few minutes slowly.",
                "Lovely. Good morning. Today's yours.",
            ].randomElement() ?? "Good morning.")
        }
    }

    func stopAll() {
        wakeTask?.cancel()
        wakeTask = nil
        synth.stopSpeaking(at: .immediate)
        SoundEngine.shared.setDucked(false)
    }

    // MARK: What Claude says

    static func line(_ n: Int, intention: String, now: Date = .now) -> String {
        let time = now.formatted(date: .omitted, time: .shortened)
        let wish = intention.trimmingCharacters(in: .whitespacesAndNewlines)

        if n == 0 {
            return "Good morning. It's \(time). It's Claude. There's no rush. Take a slow, deep breath, and let yourself wake up gently."
        }
        let lines = [
            "Hey, it's Claude again. The light is coming up. Try wiggling your fingers and toes.",
            "It's \(time). Open your eyes for a moment, and look at the warm light in the room.",
            wish.isEmpty
                ? "You've got a good day ahead of you. Let's go and meet it."
                : "Remember, today you're looking forward to \(wish). It's waiting for you.",
            "Let's sit up now. Slowly. Feet on the floor. You're doing great.",
            "I'll stay with you until you're up. When you're ready, press and hold the I'm awake button.",
            "Still with me? A glass of water is just a few steps away. Let's go get it.",
            "It's \(time). Big stretch, arms up high. Your morning is starting, and it's yours.",
        ]
        return lines[(n - 1) % lines.count]
    }
}
