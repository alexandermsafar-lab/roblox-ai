import AVFoundation
import SwiftUI

/// The signature experience. Leave it open on the charger overnight.
///
/// Night:   almost-black, a large subdued rose clock, nothing else.
/// Sunrise: a warm glow rises behind the clock (ember → burnt orange → amber)
///          while the soundscape rises from silence.
/// Wake:    greeting, clock, your note, Claude's words, and "I'm awake".
///          An AlarmKit chime 10 minutes later is the safety net.
struct NightstandView: View {
    @Environment(WakeStore.self) private var store
    @Environment(AppRouter.self) private var router
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var alarm: Date?
    @State private var sessionStart = Date.now
    @State private var now = Date.now
    @State private var progress: Double = 0
    @State private var showControls = true
    @State private var originalBrightness: CGFloat?
    @State private var lastBrightness: CGFloat = -1
    @State private var isCharging = true
    @State private var volumeTooLow = false
    @State private var voiceStarted = false

    private var voice: ClaudeVoice { ClaudeVoice.shared }

    private var sunriseStart: Date? {
        alarm?.addingTimeInterval(-Double(store.sunriseMinutes) * 60)
    }

    private var phase: Phase {
        guard let alarm, let sunriseStart else { return .night }
        if now >= alarm { return .awake }
        if now >= sunriseStart { return .sunrise }
        return .night
    }

    private enum Phase { case night, sunrise, awake }

    var body: some View {
        ZStack {
            atmosphere
            VStack(spacing: 0) {
                switch phase {
                case .night, .sunrise: bedsideClock
                case .awake: wakeScreen
                }
            }
            .padding(.horizontal, Theme.margin)
            .animation(Theme.Motion.screen, value: phase)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            guard phase != .awake else { return }
            withAnimation(Theme.Motion.small) { showControls.toggle() }
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .task { await run() }
        .onDisappear { leave() }
    }

    // MARK: Atmosphere

    /// Sunlight entering a bedroom: the sky warms from below while a soft glow
    /// gathers behind the clock. Only gentle opacity and gradient changes.
    private var atmosphere: some View {
        GeometryReader { geo in
            ZStack {
                LinearGradient(
                    colors: [Theme.sunriseColor(progress * 0.3), Theme.sunriseColor(progress * 0.9)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                RadialGradient(
                    colors: [Theme.amber.opacity(0.55), Theme.ember.opacity(0.25), .clear],
                    center: UnitPoint(x: 0.5, y: reduceMotion ? 0.42 : 0.78 - 0.36 * progress),
                    startRadius: 0,
                    endRadius: geo.size.width * 1.1
                )
                .opacity(progress)
            }
            .animation(.linear(duration: 1), value: progress)
        }
        .ignoresSafeArea()
    }

    /// Night: dim rose. Sunrise: eases to ivory, then to ink once the room is bright.
    private var clockColor: Color {
        switch phase {
        case .night:
            return Theme.rose.opacity(0.5)
        case .sunrise, .awake:
            let toIvory = Theme.rose.opacity(0.5).mix(with: Theme.ivory, by: Theme.smoothstep(0, 0.3, progress))
            return toIvory.mix(with: Theme.ink, by: Theme.smoothstep(0.65, 0.9, progress))
        }
    }

    // MARK: Night & sunrise

    private var bedsideClock: some View {
        VStack(spacing: Theme.Space.s) {
            Spacer()
            ClockText(date: now, color: clockColor)

            Group {
                if phase == .sunrise {
                    Text("The sun is coming up. No rush.")
                } else if showControls, let alarm {
                    Text(store.voiceEnabled
                         ? "Claude wakes you at \(alarm.formatted(date: .omitted, time: .shortened))"
                         : "Waking you at \(alarm.formatted(date: .omitted, time: .shortened))")
                } else if alarm == nil {
                    Text("No wake-up days selected")
                }
            }
            .font(.subheadline)
            .foregroundStyle(clockColor.opacity(0.8))
            .transition(.opacity)

            if phase == .night && showControls {
                nightHints.transition(.opacity)
            }

            Spacer()

            if showControls {
                Button("Exit Nightstand mode", action: exitToHome)
                    .font(.footnote)
                    .foregroundStyle(clockColor.opacity(0.7))
                    .frame(minHeight: 44)
                    .padding(.bottom, Theme.Space.m)
                    .transition(.opacity)
            }
        }
    }

    private var nightHints: some View {
        VStack(spacing: 6) {
            if let alarm, store.voiceEnabled {
                Text("Backup chime at \(alarm.addingTimeInterval(600).formatted(date: .omitted, time: .shortened))")
            }
            if !isCharging {
                Label("Plug in your phone for the night", systemImage: "powerplug")
            }
            if volumeTooLow && store.voiceEnabled {
                Label("Turn the volume up a little to hear Claude", systemImage: "speaker.wave.1")
            }
        }
        .font(.footnote)
        .foregroundStyle(Theme.rose.opacity(0.45))
    }

    // MARK: Wake-up screen

    private var wakeScreen: some View {
        VStack(spacing: Theme.Space.m) {
            Spacer(minLength: Theme.Space.xl)

            VStack(spacing: Theme.Space.xs) {
                Text("Good morning")
                    .font(.system(.title3, design: .rounded).weight(.medium))
                    .foregroundStyle(clockColor.opacity(0.85))
                ClockText(date: now, color: clockColor)
            }

            if !store.intention.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    Text("Last night you wrote")
                        .font(.footnote)
                        .foregroundStyle(Theme.cream)
                    Text(store.intention)
                        .font(.gwNote)
                        .foregroundStyle(Theme.ivory)
                        .lineSpacing(4)
                }
                .padding(Theme.Space.m)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.night.opacity(0.5), in: RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
            }

            Text(encouragement)
                .font(.body)
                .multilineTextAlignment(.center)
                .foregroundStyle(clockColor.opacity(0.9))
                .lineSpacing(3)
                .frame(maxWidth: 340)
                .contentTransition(.opacity)
                .animation(Theme.Motion.screen, value: encouragement)

            Spacer()

            HoldToConfirmButton(title: "I'm awake", captionColor: Theme.ink.opacity(0.75), action: wakeUp)
                .padding(.bottom, Theme.Space.l)
        }
    }

    /// What Claude is saying right now, so the words are there even half-asleep.
    private var encouragement: String {
        voice.currentLine ?? "Take your time. Sit up whenever you're ready."
    }

    // MARK: Behaviour

    private func run() async {
        sessionStart = .now
        alarm = store.nextAlarm()
        if DemoMode.isActive {
            alarm = DemoMode.alarm(sunriseMinutes: store.sunriseMinutes)
        }
        if DemoMode.isActive && !DemoMode.isLive {
            voiceStarted = true
            if DemoMode.value == "wake" { ClaudeVoice.shared.showPreviewLine(DemoMode.sampleLine) }
            while !Task.isCancelled {
                now = .now
                if let alarm, let sunriseStart, phase == .sunrise {
                    progress = now.timeIntervalSince(sunriseStart) / alarm.timeIntervalSince(sunriseStart)
                } else {
                    progress = phase == .awake ? 1 : 0
                }
                try? await Task.sleep(for: .seconds(1))
            }
            return
        }
        UIApplication.shared.isIdleTimerDisabled = true
        UIDevice.current.isBatteryMonitoringEnabled = true
        originalBrightness = screen?.brightness
        SoundEngine.shared.start()

        if let alarm {
            await store.armNightstandBackup(for: alarm)
            if store.voiceEnabled {
                ClaudeVoice.shared.say(
                    "Goodnight. Sleep well. I'll wake you gently at \(alarm.formatted(date: .omitted, time: .shortened)).",
                    volume: 0.5
                )
            }
        }

        // Hide the hints after a few seconds so the room stays dark.
        Task {
            try? await Task.sleep(for: .seconds(12))
            withAnimation(.easeInOut(duration: 2)) { showControls = false }
        }

        while !Task.isCancelled {
            tick()
            try? await Task.sleep(for: .seconds(1))
        }
    }

    private func tick() {
        now = .now
        isCharging = UIDevice.current.batteryState != .unplugged
        volumeTooLow = AVAudioSession.sharedInstance().outputVolume < 0.3

        let maxVolume = store.maxVolume

        switch phase {
        case .night:
            progress = 0
            let asleepFor = now.timeIntervalSince(sessionStart)
            if store.sleepSoundsEnabled && asleepFor < 30 * 60 {
                // Soft rain that fades out as you fall asleep.
                let fade = 1 - asleepFor / (30 * 60)
                SoundEngine.shared.set(soundscape: .rain, volume: maxVolume * 0.45 * fade * fade)
            } else {
                // Silent, but the engine keeps running so iOS keeps the sunrise alive.
                SoundEngine.shared.set(soundscape: store.soundscape, volume: 0)
            }
            setBrightness(0)

        case .sunrise:
            guard let alarm, let sunriseStart else { return }
            let p = now.timeIntervalSince(sunriseStart) / alarm.timeIntervalSince(sunriseStart)
            progress = max(0, min(1, p))
            // Ears are logarithmic: a steep curve keeps the first minutes almost inaudible.
            SoundEngine.shared.set(soundscape: store.soundscape, volume: maxVolume * pow(progress, 2.2))
            setBrightness(pow(progress, 1.6))

        case .awake:
            progress = 1
            // The soundscape settles lower so Claude's voice is clear. Volume never rises.
            SoundEngine.shared.set(soundscape: store.soundscape, volume: maxVolume * (store.voiceEnabled ? 0.6 : 1))
            setBrightness(1)
            if store.voiceEnabled && !voiceStarted {
                voiceStarted = true
                ClaudeVoice.shared.startWaking(intention: store.intention)
            }
        }
    }

    private var screen: UIScreen? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first?.screen
    }

    private func setBrightness(_ value: Double) {
        let target = CGFloat(0.01 + 0.99 * max(0, min(1, value)))
        guard abs(target - lastBrightness) > 0.005 else { return }
        lastBrightness = target
        screen?.brightness = target
    }

    private func wakeUp() {
        store.markAwake()
        ClaudeVoice.shared.stopWaking(sayGoodMorning: store.voiceEnabled)
        SoundEngine.shared.fadeOutAndStop()
        router.screen = .morning
    }

    private func exitToHome() {
        ClaudeVoice.shared.stopAll()
        SoundEngine.shared.fadeOutAndStop()
        router.screen = .home
    }

    private func leave() {
        UIApplication.shared.isIdleTimerDisabled = false
        if let originalBrightness {
            screen?.brightness = max(originalBrightness, phase == .night ? 0 : 0.6)
        }
    }
}
