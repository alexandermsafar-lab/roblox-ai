import SwiftUI

struct HomeView: View {
    @Environment(WakeStore.self) private var store
    @Environment(AppRouter.self) private var router
    @State private var previewing: Soundscape?
    @FocusState private var intentionFocused: Bool

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                header
                alarmCard
                sunriseCard
                voiceCard
                eveningCard
                sleepCard
                whyCard
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 120)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.night.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) { nightstandButton }
        .task(id: store.alarmKey) { await store.syncAlarm() }
        .task(id: "\(store.windDownEnabled)-\(store.sleepCycles)-\(store.alarmKey)") { await store.syncWindDown() }
        .onDisappear { stopPreview() }
    }

    // MARK: Header

    private var header: some View {
        VStack(spacing: 6) {
            Text("GentleWake")
                .font(.system(.title3, design: .rounded).weight(.semibold))
                .foregroundStyle(.secondary)
            Text(store.wakeTimeText)
                .font(.system(size: 76, weight: .thin, design: .rounded))
                .monospacedDigit()
            if let next = store.nextAlarm() {
                Text("Sunrise starts \(next.addingTimeInterval(-Double(store.sunriseMinutes) * 60).formatted(date: .omitted, time: .shortened)) · rings \(next.formatted(.relative(presentation: .named)))")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if store.streak > 0 {
                Label("\(store.streak)-day gentle-wake streak", systemImage: "flame.fill")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.amber)
                    .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(Theme.dawn).opacity(0.55))
        .padding(.top, 8)
    }

    // MARK: Alarm

    private var alarmCard: some View {
        @Bindable var store = store
        return Card(title: "Wake-up time", icon: "alarm.fill") {
            DatePicker("Time", selection: wakeTimeBinding, displayedComponents: .hourAndMinute)
                .datePickerStyle(.wheel)
                .labelsHidden()
                .frame(maxWidth: .infinity)
                .frame(height: 140)
                .clipped()

            WeekdayPicker(selection: $store.weekdays)

            alarmStatusRow
        }
    }

    @ViewBuilder
    private var alarmStatusRow: some View {
        switch store.alarmStatus {
        case .scheduled:
            Label("Backup alarm set. It rings softly even if the app is closed or your phone is on silent.", systemImage: "checkmark.seal.fill")
                .font(.footnote).foregroundStyle(Theme.sage)
        case .scheduling, .unknown:
            Label("Setting alarm…", systemImage: "hourglass").font(.footnote).foregroundStyle(.secondary)
        case .denied:
            VStack(alignment: .leading, spacing: 6) {
                Label("GentleWake isn't allowed to set alarms.", systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote).foregroundStyle(.yellow)
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                }
                .font(.footnote.weight(.semibold))
            }
        case .failed(let message):
            Label("Couldn't set alarm: \(message)", systemImage: "xmark.octagon.fill")
                .font(.footnote).foregroundStyle(.red)
        }
    }

    private var wakeTimeBinding: Binding<Date> {
        Binding {
            Calendar.current.date(bySettingHour: store.wakeHour, minute: store.wakeMinute, second: 0, of: .now) ?? .now
        } set: { date in
            let comps = Calendar.current.dateComponents([.hour, .minute], from: date)
            store.wakeHour = comps.hour ?? 7
            store.wakeMinute = comps.minute ?? 0
        }
    }

    // MARK: Sunrise

    private var sunriseCard: some View {
        @Bindable var store = store
        return Card(title: "Sunrise wake-up", icon: "sunrise.fill") {
            Text("In Nightstand mode your screen slowly glows from deep red to warm daylight while sound rises from silence, so your body wakes up gradually from light sleep.")
                .font(.subheadline).foregroundStyle(.secondary)

            Picker("Length", selection: $store.sunriseMinutes) {
                ForEach([10, 20, 30, 45], id: \.self) { Text("\($0) min").tag($0) }
            }
            .pickerStyle(.segmented)

            VStack(spacing: 8) {
                ForEach(Soundscape.allCases) { scape in
                    HStack {
                        Button {
                            store.soundscape = scape
                            Sfx.tap.play()
                        } label: {
                            HStack {
                                Image(systemName: scape.icon).frame(width: 26)
                                Text(scape.title)
                                Spacer()
                                if store.soundscape == scape {
                                    Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.amber)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        Button {
                            togglePreview(scape)
                        } label: {
                            Image(systemName: previewing == scape ? "stop.circle.fill" : "play.circle")
                                .font(.title2)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(Theme.amber)
                    }
                    .padding(.vertical, 6)
                }
            }

            HStack {
                Image(systemName: "speaker.fill").foregroundStyle(.secondary)
                Slider(value: $store.maxVolume, in: 0.15...1)
                    .onChange(of: store.maxVolume) { _, v in
                        if let previewing { SoundEngine.shared.set(soundscape: previewing, volume: v) }
                    }
                Image(systemName: "speaker.wave.3.fill").foregroundStyle(.secondary)
            }
            Text("Peak volume at wake-up time. Keep it lower than you think: the slow rise does the work.")
                .font(.caption).foregroundStyle(.secondary)

            Toggle("Fall-asleep sounds (fade out over 30 min)", isOn: $store.sleepSoundsEnabled)
                .font(.subheadline)
        }
    }

    private func togglePreview(_ scape: Soundscape) {
        if previewing == scape {
            stopPreview()
        } else {
            previewing = scape
            SoundEngine.shared.start()
            SoundEngine.shared.set(soundscape: scape, volume: store.maxVolume)
        }
    }

    private func stopPreview() {
        guard previewing != nil else { return }
        previewing = nil
        SoundEngine.shared.fadeOutAndStop()
    }

    // MARK: Claude's voice

    private var voiceCard: some View {
        @Bindable var store = store
        return Card(title: "Claude wakes you up", icon: "waveform") {
            Text("At wake-up time Claude talks to you in a calm voice: the time, your reason to get up, a nudge to sit up. It keeps going, softly, until you hold \"I'm awake\".")
                .font(.subheadline).foregroundStyle(.secondary)

            Toggle("Claude's wake-up voice", isOn: $store.voiceEnabled)
                .font(.subheadline)

            HStack {
                Label(ClaudeVoice.voiceDescription, systemImage: "person.wave.2.fill")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Test voice") {
                    Sfx.tap.play()
                    ClaudeVoice.shared.say(ClaudeVoice.line(0, intention: store.intention))
                }
                .font(.footnote.weight(.semibold))
            }

            if !ClaudeVoice.hasNaturalVoice {
                Text("For a natural, human-sounding voice, download a Premium voice: Settings → Accessibility → Spoken Content → Voices → English → \"Zoe (Premium)\" or \"Ava (Premium)\". Then reopen GentleWake.")
                    .font(.caption)
                    .foregroundStyle(Theme.rose)
            }
        }
    }

    // MARK: Evening intention

    private var eveningCard: some View {
        @Bindable var store = store
        return Card(title: "Tomorrow's reason to get up", icon: "heart.text.square.fill") {
            Text("Write one small thing you're looking forward to. It's the first thing you'll see in the morning. Having something to look forward to makes getting up feel like your choice.")
                .font(.subheadline).foregroundStyle(.secondary)
            TextField("Fresh coffee on the balcony, gym with Sam, new episode…", text: $store.intention, axis: .vertical)
                .lineLimit(1...4)
                .focused($intentionFocused)
                .padding(12)
                .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 14))
                .submitLabel(.done)
        }
    }

    // MARK: Sleep cycles

    private var sleepCard: some View {
        @Bindable var store = store
        return Card(title: "Bedtime for an easy morning", icon: "moon.zzz.fill") {
            Text("Sleep runs in ~90 min cycles. Waking at the end of one (light sleep) avoids that groggy, hit-by-a-truck feeling. Pick a bedtime:")
                .font(.subheadline).foregroundStyle(.secondary)

            HStack(spacing: 10) {
                ForEach([6, 5, 4], id: \.self) { cycles in
                    let bed = BedtimeAdvisor.bedtimeMinutes(wakeHour: store.wakeHour, wakeMinute: store.wakeMinute, cycles: cycles)
                    Button {
                        store.sleepCycles = cycles
                        Sfx.tap.play()
                    } label: {
                        VStack(spacing: 4) {
                            Text(BedtimeAdvisor.text(forMinutes: bed)).font(.headline).monospacedDigit()
                            Text(BedtimeAdvisor.sleepText(cycles: cycles)).font(.caption2)
                            if cycles >= 5 { Text("best").font(.caption2.weight(.bold)).foregroundStyle(Theme.sage) }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(cornerRadius: 14)
                                .fill(store.sleepCycles == cycles ? Theme.amber.opacity(0.25) : Color.white.opacity(0.05))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(store.sleepCycles == cycles ? Theme.amber : .clear, lineWidth: 1.5)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            Text("Includes ~15 min to fall asleep.")
                .font(.caption).foregroundStyle(.secondary)

            Toggle("Remind me to wind down 30 min before", isOn: $store.windDownEnabled)
                .font(.subheadline)
        }
    }

    // MARK: Why it works

    private var whyCard: some View {
        Card(title: "Why this wakes you up happy", icon: "sparkles") {
            VStack(alignment: .leading, spacing: 10) {
                tip("sunrise.fill", "Light before sound", "Gradually brightening light tells your brain it's morning and lowers melatonin before the alarm.")
                tip("waveform", "A kind voice, not a siren", "Being spoken to calmly by name and reminded of something you're looking forward to wakes you without the stress jolt.")
                tip("waveform.path", "Sound rises from silence", "A sudden loud alarm triggers a stress response. A 20–30 min fade brings you up through light sleep instead.")
                tip("moon.zzz.fill", "Full sleep cycles", "Going to bed on a 90-minute boundary means you're far less likely to be in deep sleep at 7:00.")
                tip("calendar", "Same time every day", "A consistent wake time, weekends included, sets your body clock so 7:00 starts to feel natural.")
                tip("heart.fill", "A reason to get up", "Starting the day with something you chose makes waking feel voluntary, not forced.")
                tip("sun.max.fill", "Daylight & water first", "Morning light and a glass of water are the fastest, coffee-free way to clear grogginess.")
            }
        }
    }

    private func tip(_ icon: String, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon).foregroundStyle(Theme.amber).frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(text).font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    // MARK: Nightstand button

    private var nightstandButton: some View {
        Button {
            stopPreview()
            Sfx.tap.play()
            intentionFocused = false
            router.screen = .nightstand
        } label: {
            Label("Start Nightstand mode", systemImage: "moon.stars.fill")
                .font(.system(.headline, design: .rounded))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
                .background(Theme.warmButton, in: Capsule())
                .foregroundStyle(Theme.ink)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .background(
            LinearGradient(colors: [Theme.night.opacity(0), Theme.night], startPoint: .top, endPoint: .center)
                .ignoresSafeArea()
        )
    }
}

struct WeekdayPicker: View {
    @Binding var selection: Set<Int>

    var body: some View {
        let symbols = Calendar.current.veryShortWeekdaySymbols
        let first = Calendar.current.firstWeekday
        let order = (0..<7).map { (first - 1 + $0) % 7 + 1 }

        HStack(spacing: 6) {
            ForEach(order, id: \.self) { day in
                let on = selection.contains(day)
                Button {
                    if on { selection.remove(day) } else { selection.insert(day) }
                    Sfx.tap.play()
                } label: {
                    Text(symbols[day - 1])
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .background(Circle().fill(on ? Theme.amber : Color.white.opacity(0.08)))
                        .foregroundStyle(on ? Color.black : Color.secondary)
                }
                .buttonStyle(.plain)
            }
        }
    }
}
