import SwiftUI

/// The evening screen: quiet, with tomorrow's note as the centrepiece and one
/// primary action. Every setting lives one tap away in the settings sheet.
struct HomeView: View {
    @Environment(WakeStore.self) private var store
    @Environment(AppRouter.self) private var router
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var showSettings = false
    @State private var appeared = false
    @FocusState private var noteFocused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.l) {
                topBar
                hero
                noteSection
                bedtimeHint
            }
            .padding(.horizontal, Theme.margin)
            .padding(.bottom, Theme.Space.l)
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared || reduceMotion ? 0 : 12)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.backdrop)
        .safeAreaInset(edge: .bottom) { primaryAction }
        .sheet(isPresented: $showSettings) {
            SettingsView()
                .presentationBackground(Theme.night)
        }
        .task(id: store.alarmKey) { await store.syncAlarm() }
        .task(id: "\(store.windDownEnabled)-\(store.sleepCycles)-\(store.alarmKey)") { await store.syncWindDown() }
        .onAppear {
            withAnimation(Theme.Motion.appear) { appeared = true }
            if DemoMode.value == "settings" { showSettings = true }
        }
    }

    // MARK: Sections

    private var topBar: some View {
        HStack {
            Text("GentleWake")
                .font(.system(.subheadline, design: .rounded).weight(.semibold))
                .foregroundStyle(Theme.warmGrey)
            Spacer()
            Button {
                showSettings = true
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.body.weight(.medium))
                    .frame(width: 44, height: 44)
                    .glassEffect(.regular.tint(Theme.surface.opacity(0.6)), in: Circle())
            }
            .foregroundStyle(Theme.cream)
            .accessibilityLabel("Alarm and sound settings")
        }
        .padding(.top, Theme.Space.xs)
    }

    private var hero: some View {
        Button {
            showSettings = true
        } label: {
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text("Tomorrow")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Theme.warmGrey)
                ClockText(date: wakeDate, color: Theme.ivory)
                Text(heroSubtitle)
                    .font(.subheadline)
                    .foregroundStyle(Theme.cream)
                alarmProblem
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens alarm settings")
        .padding(.top, Theme.Space.s)
    }

    private var wakeDate: Date {
        store.nextAlarm() ?? Calendar.current.date(bySettingHour: store.wakeHour, minute: store.wakeMinute, second: 0, of: .now) ?? .now
    }

    private var heroSubtitle: String {
        guard let next = store.nextAlarm() else { return "No wake-up days selected" }
        let sunrise = next.addingTimeInterval(-Double(store.sunriseMinutes) * 60)
        return "Sunrise from \(sunrise.formatted(date: .omitted, time: .shortened)) · " +
            (store.voiceEnabled ? "Claude wakes you gently" : "a soft chime wakes you")
    }

    @ViewBuilder
    private var alarmProblem: some View {
        switch store.alarmStatus {
        case .denied:
            Label("Alarms aren't allowed yet. Tap to fix.", systemImage: "exclamationmark.circle")
                .font(.footnote).foregroundStyle(Theme.rose)
        case .failed:
            Label("The backup alarm couldn't be set. Tap to check.", systemImage: "exclamationmark.circle")
                .font(.footnote).foregroundStyle(Theme.rose)
        default:
            EmptyView()
        }
    }

    private var noteSection: some View {
        @Bindable var store = store
        return VStack(alignment: .leading, spacing: Theme.Space.s) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Something to look forward to.")
                    .font(.gwSection)
                Text("Leave tomorrow-you a little reminder.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.cream)
            }

            TextField(
                "",
                text: $store.intention,
                prompt: Text("What's one thing worth waking up for?").foregroundStyle(Theme.warmGrey.opacity(0.8)),
                axis: .vertical
            )
            .font(.gwNote)
            .lineLimit(2...5)
            .focused($noteFocused)
            .lineSpacing(4)
            .surfaceCard()
            .overlay(
                RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                    .strokeBorder(Theme.amber.opacity(noteFocused ? 0.35 : 0.08), lineWidth: 1)
            )

            if !noteFocused && !store.intention.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Label("Your morning has a little something waiting.", systemImage: "checkmark")
                    .font(.footnote)
                    .foregroundStyle(Theme.amber)
                    .transition(.opacity)
            }
        }
        .animation(Theme.Motion.small, value: noteFocused)
    }

    private var bedtimeHint: some View {
        let bed = BedtimeAdvisor.bedtimeMinutes(wakeHour: store.wakeHour, wakeMinute: store.wakeMinute, cycles: store.sleepCycles)
        return VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Label("For an easy morning, aim for bed around \(BedtimeAdvisor.text(forMinutes: bed)).", systemImage: "moon")
                .font(.subheadline)
                .foregroundStyle(Theme.warmGrey)
            if store.streak > 1 {
                Text("\(store.streak) gentle mornings in a row")
                    .font(.footnote)
                    .foregroundStyle(Theme.warmGrey.opacity(0.8))
            }
        }
    }

    private var primaryAction: some View {
        Button {
            noteFocused = false
            Sfx.tap.play()
            router.screen = .nightstand
        } label: {
            Label("Start Nightstand mode", systemImage: "moon.stars")
        }
        .buttonStyle(PrimaryButtonStyle())
        .padding(.horizontal, Theme.margin)
        .padding(.bottom, Theme.Space.xs)
        .padding(.top, Theme.Space.s)
        .background(
            LinearGradient(colors: [Theme.night.opacity(0), Theme.night], startPoint: .top, endPoint: .center)
                .ignoresSafeArea()
        )
    }
}
