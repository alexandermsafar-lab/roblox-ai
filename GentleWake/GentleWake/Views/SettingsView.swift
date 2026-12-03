import AVFoundation
import SwiftUI

/// Every setting in one calm, native list.
struct SettingsView: View {
    @Environment(WakeStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var previewing = false

    var body: some View {
        NavigationStack {
            Form {
                wakeSection
                sunriseSection
                voiceSection
                bedtimeSection
                whySection
            }
            .scrollContentBackground(.hidden)
            .background(Theme.night)
            .navigationTitle("Alarm & Sounds")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .tint(Theme.amber)
        .onDisappear { stopPreview() }
    }

    // MARK: Wake-up

    private var wakeSection: some View {
        @Bindable var store = store
        return Section {
            DatePicker("Wake up at", selection: wakeTimeBinding, displayedComponents: .hourAndMinute)
                .datePickerStyle(.wheel)
                .labelsHidden()
                .frame(maxWidth: .infinity)

            WeekdayPicker(selection: $store.weekdays)
                .padding(.vertical, 4)

            alarmStatusRow
        } header: {
            Text("Wake-up")
        } footer: {
            Text(backupExplanation)
        }
        .listRowBackground(Theme.surface)
    }

    private var backupExplanation: String {
        let wake = store.wakeTimeText
        let backup = WakeStore.timeText(hour: (store.wakeHour + (store.wakeMinute + 10) / 60) % 24, minute: (store.wakeMinute + 10) % 60)
        return "Wake-up \(wake): sunrise and Claude's voice. Backup alarm: a soft chime at \(backup) while Nightstand mode is on, or at \(wake) if it's off, so you're never late."
    }

    @ViewBuilder
    private var alarmStatusRow: some View {
        switch store.alarmStatus {
        case .scheduled:
            Label("Backup alarm is set", systemImage: "checkmark.circle")
                .foregroundStyle(Theme.cream)
        case .scheduling, .unknown:
            Label("Setting the backup alarm…", systemImage: "clock")
                .foregroundStyle(Theme.warmGrey)
        case .denied:
            Button {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            } label: {
                Label("Allow alarms in Settings", systemImage: "exclamationmark.circle")
            }
            .foregroundStyle(Theme.rose)
        case .failed(let message):
            Label("Couldn't set the backup alarm: \(message)", systemImage: "exclamationmark.circle")
                .foregroundStyle(Theme.rose)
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

    private var sunriseSection: some View {
        @Bindable var store = store
        return Section {
            Picker("Sunrise length", selection: $store.sunriseMinutes) {
                ForEach([10, 20, 30, 45], id: \.self) { Text("\($0) min").tag($0) }
            }
            .pickerStyle(.segmented)
            .padding(.vertical, 4)

            Picker("Soundscape", selection: $store.soundscape) {
                ForEach(Soundscape.allCases) { scape in
                    Label(scape.title, systemImage: scape.icon).tag(scape)
                }
            }
            .onChange(of: store.soundscape) { _, scape in
                if previewing { SoundEngine.shared.set(soundscape: scape, volume: store.maxVolume) }
            }

            Button {
                previewing ? stopPreview() : startPreview()
            } label: {
                Label(previewing ? "Stop preview" : "Preview soundscape", systemImage: previewing ? "stop.circle" : "play.circle")
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Image(systemName: "speaker.fill").foregroundStyle(Theme.warmGrey)
                    Slider(value: $store.maxVolume, in: 0.15...1)
                        .onChange(of: store.maxVolume) { _, v in
                            if previewing { SoundEngine.shared.set(soundscape: store.soundscape, volume: v) }
                        }
                    Image(systemName: "speaker.wave.2.fill").foregroundStyle(Theme.warmGrey)
                }
                Text("Peak volume at wake-up. Lower than you think is best.")
                    .font(.footnote)
                    .foregroundStyle(Theme.warmGrey)
            }

            Toggle("Rain while I fall asleep", isOn: $store.sleepSoundsEnabled)
        } header: {
            Text("Sunrise")
        } footer: {
            Text("The screen glows from ember to warm amber while the sound rises from silence.")
        }
        .listRowBackground(Theme.surface)
    }

    private func startPreview() {
        previewing = true
        SoundEngine.shared.start()
        SoundEngine.shared.set(soundscape: store.soundscape, volume: store.maxVolume)
    }

    private func stopPreview() {
        guard previewing else { return }
        previewing = false
        SoundEngine.shared.fadeOutAndStop()
    }

    // MARK: Voice

    private var voiceSection: some View {
        @Bindable var store = store
        return Section {
            Toggle("Claude wakes me up", isOn: $store.voiceEnabled)

            if store.voiceEnabled {
                Picker("Voice", selection: $store.voiceIdentifier) {
                    Text("Automatic (most natural)").tag("")
                    ForEach(ClaudeVoice.englishVoices, id: \.identifier) { voice in
                        Text(ClaudeVoice.describe(voice)).tag(voice.identifier)
                    }
                }
                .pickerStyle(.navigationLink)

                Button {
                    ClaudeVoice.shared.say(ClaudeVoice.line(0, intention: store.intention))
                } label: {
                    Label("Hear Claude", systemImage: "waveform")
                }
            }
        } header: {
            Text("Claude's voice")
        } footer: {
            if store.voiceEnabled && !ClaudeVoice.hasNaturalVoice {
                Text("For a natural voice, download one: Settings → Accessibility → Spoken Content → Voices → English → Zoe or Ava (Premium).")
            } else {
                Text("Claude speaks calmly about every 45 seconds until you hold \"I'm awake\". It never gets louder.")
            }
        }
        .listRowBackground(Theme.surface)
    }

    // MARK: Bedtime

    private var bedtimeSection: some View {
        @Bindable var store = store
        return Section {
            Picker("Bedtime", selection: $store.sleepCycles) {
                ForEach([6, 5, 4], id: \.self) { cycles in
                    let bed = BedtimeAdvisor.bedtimeMinutes(wakeHour: store.wakeHour, wakeMinute: store.wakeMinute, cycles: cycles)
                    Text("\(BedtimeAdvisor.text(forMinutes: bed))  ·  \(BedtimeAdvisor.sleepText(cycles: cycles))").tag(cycles)
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()

            Toggle("Wind-down reminder", isOn: $store.windDownEnabled)
        } header: {
            Text("Bedtime")
        } footer: {
            Text("Times line up with full 90-minute sleep cycles, so you wake from light sleep. The reminder comes 30 minutes before.")
        }
        .listRowBackground(Theme.surface)
    }

    // MARK: Why it works

    private var whySection: some View {
        Section {
            DisclosureGroup("Why GentleWake works") {
                VStack(alignment: .leading, spacing: Theme.Space.s) {
                    tip("Light before sound", "Warm light lowers melatonin before the alarm, so you're half awake already.")
                    tip("Sound rises from silence", "No sudden noise, so no stress jolt.")
                    tip("A kind voice", "Being spoken to calmly feels like an invitation, not an interruption.")
                    tip("Full sleep cycles", "Waking from light sleep avoids that heavy, groggy feeling.")
                    tip("Something to look forward to", "A reason to get up makes it your choice.")
                }
                .padding(.vertical, Theme.Space.xs)
            }
        }
        .listRowBackground(Theme.surface)
    }

    private func tip(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.subheadline.weight(.semibold))
            Text(text).font(.footnote).foregroundStyle(Theme.cream)
        }
    }
}

struct WeekdayPicker: View {
    @Binding var selection: Set<Int>

    var body: some View {
        let calendar = Calendar.current
        let symbols = calendar.veryShortWeekdaySymbols
        let names = calendar.weekdaySymbols
        let order = (0..<7).map { (calendar.firstWeekday - 1 + $0) % 7 + 1 }

        HStack(spacing: 6) {
            ForEach(order, id: \.self) { day in
                let on = selection.contains(day)
                Button {
                    withAnimation(Theme.Motion.press) {
                        if on { selection.remove(day) } else { selection.insert(day) }
                    }
                } label: {
                    Text(symbols[day - 1])
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Circle().fill(on ? Theme.amber : Theme.plum.opacity(0.6)))
                        .foregroundStyle(on ? Theme.ink : Theme.cream)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(names[day - 1])
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
}
