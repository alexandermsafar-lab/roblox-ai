import SwiftUI

/// A gentle progression, not a to-do list: one small step at a time.
struct MorningView: View {
    @Environment(WakeStore.self) private var store
    @Environment(AppRouter.self) private var router
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Index of the step you're on (== steps.count when all are done).
    @State private var current = 0
    @State private var showBreathing = false
    @State private var appeared = false

    private struct Step {
        let icon: String
        let title: String
        let detail: String
        let action: String
    }

    private let steps: [Step] = [
        Step(icon: "drop", title: "Let's start with some water.", detail: "A glass by the bed is perfect. Your body's been without it all night.", action: "Done"),
        Step(icon: "sun.max", title: "Open the curtains. Let some daylight in.", detail: "A few minutes of morning light tells your body the day has begun.", action: "Done"),
        Step(icon: "wind", title: "Take a minute for yourself.", detail: "Four slow breaths, guided. That's all.", action: "Begin"),
        Step(icon: "figure.cooldown", title: "Give your body a gentle stretch.", detail: "Reach up high, roll your shoulders, let your arms fall.", action: "Done"),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.l) {
                greeting
                if !store.intention.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    note
                }
                progression
            }
            .padding(.horizontal, Theme.margin)
            .padding(.top, Theme.Space.xl)
            .padding(.bottom, Theme.Space.l)
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared || reduceMotion ? 0 : 16)
        }
        .background(
            ZStack {
                Theme.night
                RadialGradient(
                    colors: [Theme.ember.opacity(0.28), Theme.plum.opacity(0.35), .clear],
                    center: .top, startRadius: 0, endRadius: 560
                )
            }
            .ignoresSafeArea()
        )
        .safeAreaInset(edge: .bottom) { finish }
        .sheet(isPresented: $showBreathing) {
            BreathingView { complete(2) }
                .presentationBackground(Theme.night)
        }
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.6), trigger: current)
        .onAppear {
            store.markAwake()
            // If the backup alarm brought you here, Claude can stop now.
            if ClaudeVoice.shared.isWaking { ClaudeVoice.shared.stopWaking(sayGoodMorning: store.voiceEnabled) }
            SoundEngine.shared.fadeOutAndStop()
            withAnimation(Theme.Motion.appear) { appeared = true }
        }
        .task { await store.syncAlarm() } // brings back the normal daily alarm
    }

    // MARK: Sections

    private var greeting: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text(Date.now.formatted(.dateTime.weekday(.wide).month().day()))
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Theme.warmGrey)
            Text(greetingText)
                .font(.gwHeading)
            Text("You're up. The next few minutes are just for you.")
                .font(.body)
                .foregroundStyle(Theme.cream)
        }
    }

    private var greetingText: String {
        switch Calendar.current.component(.hour, from: .now) {
        case 4..<12: return "Good morning."
        case 12..<17: return "Good afternoon."
        default: return "Hello."
        }
    }

    private var note: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text("Today you're looking forward to")
                .font(.footnote)
                .foregroundStyle(Theme.cream)
            Text(store.intention)
                .font(.gwNote)
                .lineSpacing(4)
        }
        .surfaceCard()
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                .strokeBorder(Theme.amber.opacity(0.12), lineWidth: 1)
        )
    }

    private var progression: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            HStack(spacing: 6) {
                ForEach(steps.indices, id: \.self) { i in
                    Capsule()
                        .fill(i < current ? Theme.amber : Theme.plum)
                        .frame(height: 4)
                }
            }
            .animation(Theme.Motion.small, value: current)
            .accessibilityElement()
            .accessibilityLabel("\(min(current, steps.count)) of \(steps.count) steps done")

            ForEach(steps.indices, id: \.self) { i in
                stepRow(i)
            }
        }
    }

    @ViewBuilder
    private func stepRow(_ i: Int) -> some View {
        let step = steps[i]
        if i == current {
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                Image(systemName: step.icon)
                    .font(.title2)
                    .foregroundStyle(Theme.amber)
                Text(step.title)
                    .font(.gwSection)
                Text(step.detail)
                    .font(.body)
                    .foregroundStyle(Theme.cream)
                    .lineSpacing(3)
                Button {
                    if i == 2 { showBreathing = true } else { complete(i) }
                } label: {
                    Text(step.action)
                        .font(.gwButton)
                        .foregroundStyle(Theme.amber)
                        .frame(minWidth: 96, minHeight: 44)
                        .background(Theme.amber.opacity(0.14), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
                .padding(.top, 4)
            }
            .surfaceCard()
            .transition(.opacity)
        } else {
            HStack(spacing: Theme.Space.s) {
                Image(systemName: i < current ? "checkmark.circle.fill" : step.icon)
                    .foregroundStyle(i < current ? Theme.amber : Theme.warmGrey)
                    .frame(width: 24)
                Text(step.title)
                    .font(.body)
                    .foregroundStyle(i < current ? Theme.cream : Theme.warmGrey)
            }
            .padding(.horizontal, Theme.Space.m)
            .padding(.vertical, Theme.Space.xs)
            .opacity(i < current ? 0.85 : 0.6)
            .transition(.opacity)
        }
    }

    private func complete(_ i: Int) {
        guard i == current else { return }
        Sfx.check.play()
        withAnimation(Theme.Motion.screen) { current += 1 }
    }

    private var finish: some View {
        VStack(spacing: Theme.Space.xs) {
            Button {
                store.logWake()
                Sfx.complete.play()
                store.intention = ""
                router.screen = .home
            } label: {
                Text(current >= steps.count ? "Start my day" : "I'm ready, start my day")
            }
            .buttonStyle(PrimaryButtonStyle())

            if store.streak > 1 {
                Text("\(store.streak) gentle mornings in a row")
                    .font(.footnote)
                    .foregroundStyle(Theme.warmGrey)
            }
        }
        .padding(.horizontal, Theme.margin)
        .padding(.top, Theme.Space.s)
        .padding(.bottom, Theme.Space.xs)
        .background(
            LinearGradient(colors: [Theme.night.opacity(0), Theme.night], startPoint: .top, endPoint: .center)
                .ignoresSafeArea()
        )
    }
}
