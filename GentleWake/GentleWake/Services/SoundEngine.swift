import AVFoundation

/// A tiny real-time synthesizer. Every soundscape is generated live (no audio
/// files), so it can fade in over 30 minutes from complete silence without
/// looping or clicking.
///
/// It also keeps GentleWake alive overnight: while the engine runs (even at
/// zero volume) iOS treats the app as playing audio, so the sunrise keeps
/// going with the screen locked.
final class SoundEngine: @unchecked Sendable {
    static let shared = SoundEngine()

    private let engine = AVAudioEngine()
    private var sourceNode: AVAudioSourceNode?
    private let synth = Synth()
    private var interruptionObserver: NSObjectProtocol?
    /// Bumped on every start/fade so a stale fade-out never stops a newer session.
    private var generation = 0

    var isRunning: Bool { engine.isRunning }

    func start() {
        generation += 1
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .default)
            try session.setActive(true)
        } catch {
            print("Audio session error: \(error)")
        }

        if interruptionObserver == nil {
            // A phone call or another app can interrupt us overnight; resume afterwards
            // so the sunrise still happens.
            interruptionObserver = NotificationCenter.default.addObserver(
                forName: AVAudioSession.interruptionNotification,
                object: session,
                queue: .main
            ) { [weak self] note in
                guard let self,
                      let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                      AVAudioSession.InterruptionType(rawValue: raw) == .ended,
                      self.sourceNode != nil
                else { return }
                try? AVAudioSession.sharedInstance().setActive(true)
                if !self.engine.isRunning { try? self.engine.start() }
            }
        }

        if sourceNode == nil {
            let outputFormat = engine.outputNode.inputFormat(forBus: 0)
            let sampleRate = outputFormat.sampleRate > 0 ? outputFormat.sampleRate : 44_100
            synth.sampleRate = Float(sampleRate)
            guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2) else { return }

            let synth = self.synth
            let node = AVAudioSourceNode { _, _, frameCount, audioBufferList -> OSStatus in
                let buffers = UnsafeMutableAudioBufferListPointer(audioBufferList)
                for frame in 0..<Int(frameCount) {
                    let sample = synth.nextSample()
                    for buffer in buffers {
                        let channel = UnsafeMutableBufferPointer<Float>(buffer)
                        channel[frame] = sample
                    }
                }
                return noErr
            }
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: format)
            sourceNode = node
        }

        if !engine.isRunning {
            do { try engine.start() } catch { print("Audio engine error: \(error)") }
        }
    }

    func stop() {
        synth.targetGain = 0
        engine.stop()
        // The session stays active so Claude can finish a sentence after the music stops.
    }

    /// Lowers the soundscape while Claude is speaking.
    func setDucked(_ ducked: Bool) {
        synth.duck = ducked ? 0.3 : 1
    }

    /// Smoothly glides to `volume` (0…1). Changes are de-zippered inside the synth.
    func set(soundscape: Soundscape, volume: Double) {
        synth.mode = soundscape
        synth.targetGain = Float(max(0, min(1, volume)))
    }

    /// Fades out over a couple of seconds, then stops the engine.
    func fadeOutAndStop() {
        synth.targetGain = 0
        generation += 1
        let token = generation
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            guard let self, self.generation == token else { return }
            self.stop()
        }
    }
}

// MARK: - Synth

private final class Synth: @unchecked Sendable {
    var sampleRate: Float = 44_100
    var mode: Soundscape = .dawnBirds
    var targetGain: Float = 0
    var duck: Float = 1

    private var gain: Float = 0
    private var time: Double = 0
    private var rng: UInt32 = 0x9E37_79B9

    // Pad (soft A-major 9 chord)
    private let padFrequencies: [Float] = [110, 164.81, 220, 277.18, 329.63, 493.88]
    private var padPhases: [Float] = Array(repeating: 0, count: 6)

    // Noise filters
    private var brown: Float = 0
    private var lowpass1: Float = 0
    private var lowpass2: Float = 0

    // Birds
    private var chirpLeft = 0
    private var chirpLength = 1
    private var chirpPhase: Float = 0
    private var chirpStartFreq: Float = 3000
    private var chirpEndFreq: Float = 3500
    private var trillRemaining = 0
    private var trillGap = 0

    // Bells: a few voices that ring out and decay
    private struct Bell { var freq: Float; var phase1: Float = 0; var phase2: Float = 0; var amp: Float }
    private var bells: [Bell] = []
    private let pentatonic: [Float] = [440, 493.88, 554.37, 659.25, 739.99, 880, 987.77]

    private static let twoPi: Float = 2 * .pi

    init() {
        bells.reserveCapacity(8)
    }

    private func random() -> Float {
        rng ^= rng << 13
        rng ^= rng >> 17
        rng ^= rng << 5
        return Float(rng) / Float(UInt32.max)
    }

    func nextSample() -> Float {
        // De-zipper the volume (~1 s time constant) so changes are never abrupt.
        gain += (targetGain * duck - gain) * (1 / sampleRate)
        time += 1 / Double(sampleRate)
        guard gain > 0.000_01 else { return 0 }

        let white = random() * 2 - 1
        brown = (brown + 0.02 * white) / 1.02
        lowpass1 += (white - lowpass1) * 0.08
        lowpass2 += (lowpass1 - lowpass2) * 0.08

        let value: Float
        switch mode {
        case .dawnBirds:
            value = pad(level: 0.10) + lowpass2 * 0.10 + bird() * 0.12
        case .warmChimes:
            value = pad(level: 0.09) + bell() * 0.22 + lowpass2 * 0.05
        case .ocean:
            let t = Float(time)
            let swell = 0.35 + 0.65 * (0.5 + 0.5 * sin(Self.twoPi * t / 9.0)) * (0.7 + 0.3 * sin(Self.twoPi * t / 23.0))
            value = brown * 3.2 * swell + lowpass2 * 0.25 * swell
        case .rain:
            value = lowpass2 * 0.9 + brown * 0.9
        }
        return tanh(value * gain * 1.6)
    }

    private func pad(level: Float) -> Float {
        let t = Float(time)
        var sum: Float = 0
        for i in 0..<padFrequencies.count {
            let vibrato = 1 + 0.002 * sin(Self.twoPi * t * (0.13 + Float(i) * 0.05))
            padPhases[i] += Self.twoPi * padFrequencies[i] * vibrato / sampleRate
            if padPhases[i] > Self.twoPi { padPhases[i] -= Self.twoPi }
            let breathe = 0.6 + 0.4 * sin(Self.twoPi * t * (0.05 + Float(i) * 0.017) + Float(i))
            sum += sin(padPhases[i]) * breathe
        }
        return sum / Float(padFrequencies.count) * level * 4
    }

    private func bird() -> Float {
        if chirpLeft <= 0 {
            if trillRemaining > 0 {
                trillGap -= 1
                if trillGap <= 0 { startChirp(); trillRemaining -= 1 }
            } else if random() < 1 / (sampleRate * 2.2) {
                trillRemaining = 1 + Int(random() * 4)
                startChirp()
            }
            return 0
        }
        let progress = 1 - Float(chirpLeft) / Float(chirpLength)
        let freq = chirpStartFreq + (chirpEndFreq - chirpStartFreq) * progress
        chirpPhase += Self.twoPi * freq / sampleRate
        if chirpPhase > Self.twoPi { chirpPhase -= Self.twoPi }
        chirpLeft -= 1
        if chirpLeft == 0 { trillGap = Int(sampleRate * (0.04 + random() * 0.08)) }
        let envelope = sin(.pi * progress)
        return sin(chirpPhase) * envelope * envelope
    }

    private func startChirp() {
        chirpLength = Int(sampleRate * (0.05 + random() * 0.12))
        chirpLeft = chirpLength
        chirpStartFreq = 1900 + random() * 1200
        chirpEndFreq = chirpStartFreq + (random() - 0.4) * 900
    }

    private func bell() -> Float {
        if bells.count < 4 && random() < 1 / (sampleRate * 2.8) {
            let note = pentatonic[Int(random() * Float(pentatonic.count)) % pentatonic.count]
            bells.append(Bell(freq: note, amp: 0.6 + random() * 0.4))
        }
        var sum: Float = 0
        let decay = 1 - 1.6 / sampleRate
        for i in bells.indices {
            bells[i].phase1 += Self.twoPi * bells[i].freq / sampleRate
            bells[i].phase2 += Self.twoPi * bells[i].freq * 2.76 / sampleRate
            if bells[i].phase1 > Self.twoPi { bells[i].phase1 -= Self.twoPi }
            if bells[i].phase2 > Self.twoPi { bells[i].phase2 -= Self.twoPi }
            sum += (sin(bells[i].phase1) + 0.25 * sin(bells[i].phase2)) * bells[i].amp
            bells[i].amp *= decay
        }
        bells.removeAll { $0.amp < 0.001 }
        return sum
    }
}
