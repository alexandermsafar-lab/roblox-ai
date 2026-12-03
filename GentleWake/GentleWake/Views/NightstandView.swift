import SwiftUI

/// Leave this open on your nightstand (phone on the charger, face up).
///
/// Night:   pure black screen, dim red clock (red light disturbs sleep least),
///          optional rain that fades out as you drift off.
/// Sunrise: over 10–45 min the screen glows from deep red → orange → warm
///          daylight and your soundscape rises from total silence.
/// Wake:    at your alarm time the AlarmKit alarm rings as a gentle backup.
struct NightstandView: View {
    @Environment(WakeStore.self) private var store
    @Environment(AppRouter.self) private var router

    @State private var alarm: Date?
    @State private var sessionStart = Date.now
    @State private var now = Date.now
    @State private var progress: Double = 0
    @State private var showControls = true
    @State private var originalBrightness: CGFloat?
    @State private var lastBrightness: CGFloat = -1
    @State private var isCharging = true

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
            background
            sun
            content
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.easeInOut(duration: 0.4)) { showControls.toggle() }
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .task { await run() }
        .onDisappear { leave() }
    }

    // MARK: Visuals

    private var background: some View {
        LinearGradient(
            colors: [Theme.sunriseColor(progress * 0.7), Theme.sunriseColor(min(1, progress * 1.25))],
            startPoint: .top,
            endPoint: .bottom
        )
        .animation(.linear(duration: 1), value: progress)
    }

    private var sun: some View {
        GeometryReader { geo in
            Circle()
                .fill(RadialGradient(
                    colors: [Color(red: 1, green: 0.95, blue: 0.8), Color(red: 1, green: 0.7, blue: 0.35).opacity(0.6), .clear],
                    center: .center, startRadius: 0, endRadius: geo.size.width * 0.6
                ))
                .frame(width: geo.size.width * 1.2, height: geo.size.width * 1.2)
                .position(x: geo.size.width / 2, y: geo.size.height * (1.25 - 0.55 * progress))
                .opacity(progress)
                .blur(radius: 20)
                .animation(.linear(duration: 1), value: progress)
        }
    }

    private var textColor: Color {
        switch phase {
        case .night: Color(red: 0.55, green: 0.08, blue: 0.06)
        case .sunrise: progress < 0.55 ? Color(red: 1, green: 0.85, blue: 0.7) : Color(red: 0.3, green: 0.12, blue: 0.05)
        case .awake: Color(red: 0.3, green: 0.12, blue: 0.05)
        }
    }

    private var content: some View {
        VStack(spacing: 14) {
            Spacer()

            Text(now.formatted(date: .omitted, time: .shortened))
                .font(.system(size: 88, weight: .ultraLight, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(textColor)
                .opacity(phase == .night ? 0.7 : 1)

            Group {
                switch phase {
                case .night:
                    if let alarm, let sunriseStart, showControls {
                        Text("Sunrise from \(sunriseStart.formatted(date: .omitted, time: .shortened)) · alarm \(alarm.formatted(date: .omitted, time: .shortened))")
                    } else if alarm == nil {
                        Text("No alarm days selected")
                    }
                case .sunrise:
                    Text("The sun is coming up.\nNo rush. Wake up slowly.")
                case .awake:
                    Text("Good morning ☀️")
                }
            }
            .font(.callout)
            .multilineTextAlignment(.center)
            .foregroundStyle(textColor.opacity(0.85))

            if phase == .night && showControls && !isCharging {
                Label("Plug in your phone so it lasts the night", systemImage: "powerplug.fill")
                    .font(.footnote)
                    .foregroundStyle(textColor)
            }

            Spacer()

            if phase != .night {
                Button(action: wakeUp) {
                    Label("I'm awake", systemImage: "sun.max.fill")
                        .font(.title3.weight(.semibold))
                        .padding(.horizontal, 36)
                        .padding(.vertical, 18)
                        .background(.ultraThinMaterial, in: Capsule())
                }
                .foregroundStyle(textColor)
                .transition(.opacity)
            }

            if showControls {
                Button("Exit Nightstand mode", action: exitToHome)
                    .font(.footnote)
                    .foregroundStyle(textColor.opacity(0.7))
                    .padding(.bottom, 10)
                    .transition(.opacity)
            }
        }
        .padding(.bottom, 40)
        .padding(.horizontal, 24)
    }

    // MARK: Behaviour

    private func run() async {
        sessionStart = .now
        alarm = store.nextAlarm()
        UIApplication.shared.isIdleTimerDisabled = true
        UIDevice.current.isBatteryMonitoringEnabled = true
        originalBrightness = screen?.brightness
        SoundEngine.shared.start()

        // Hide the hints after a few seconds so the room stays dark.
        Task {
            try? await Task.sleep(for: .seconds(10))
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

        // If you started Nightstand mode right after an alarm (e.g. a nap), roll to the next one.
        if let alarm, now.timeIntervalSince(alarm) > 2 * 3600 {
            self.alarm = store.nextAlarm()
        }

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
            // Ears are logarithmic: a steep curve makes the first minutes almost inaudible.
            SoundEngine.shared.set(soundscape: store.soundscape, volume: maxVolume * pow(progress, 2.2))
            setBrightness(pow(progress, 1.6))

        case .awake:
            progress = 1
            guard let alarm else { return }
            let since = now.timeIntervalSince(alarm)
            // Keep playing for a while, then fade out if nobody's there.
            let level = since < 20 * 60 ? 1 : max(0, 1 - (since - 20 * 60) / 300)
            SoundEngine.shared.set(soundscape: store.soundscape, volume: maxVolume * level)
            setBrightness(1)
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
        SoundEngine.shared.fadeOutAndStop()
        router.screen = .morning
    }

    private func exitToHome() {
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
