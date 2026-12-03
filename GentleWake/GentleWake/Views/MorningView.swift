import SwiftUI

/// A short, kind morning ritual: no puzzles, no shaking your phone, no
/// guilt. Just the few things that actually clear grogginess.
struct MorningView: View {
    @Environment(WakeStore.self) private var store
    @Environment(AppRouter.self) private var router

    @State private var done: Set<Int> = []
    @State private var showBreathing = false
    @State private var appeared = false

    private let steps: [(icon: String, title: String, detail: String)] = [
        ("drop.fill", "Drink a glass of water", "You lose water overnight. Rehydrating wakes the brain fast."),
        ("sun.max.fill", "Get daylight on your face", "Open the curtains or step outside for 2–10 min. It's the strongest signal to your body clock."),
        ("wind", "One minute of breathing", "A few slow, deep breaths clear the fog."),
        ("figure.cooldown", "Stretch for 30 seconds", "Reach up, roll your shoulders, touch your toes."),
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                greeting
                if !store.intention.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    intentionCard
                }
                stepsCard
                finishButton
            }
            .padding(16)
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : 20)
        }
        .background(
            LinearGradient(
                colors: [Color(red: 1, green: 0.78, blue: 0.5), Color(red: 0.98, green: 0.55, blue: 0.4), Color(red: 0.35, green: 0.2, blue: 0.45)],
                startPoint: .top, endPoint: .bottom
            )
            .ignoresSafeArea()
        )
        .environment(\.colorScheme, .light)
        .sheet(isPresented: $showBreathing) {
            BreathingView { done.insert(2) }
                .presentationDetents([.large])
        }
        .onAppear {
            SoundEngine.shared.fadeOutAndStop()
            withAnimation(.easeOut(duration: 1.2)) { appeared = true }
        }
    }

    private var greeting: some View {
        VStack(spacing: 8) {
            Image(systemName: "sun.horizon.fill")
                .font(.system(size: 54))
                .symbolRenderingMode(.multicolor)
                .symbolEffect(.breathe)
            Text(greetingText)
                .font(.system(.largeTitle, design: .rounded).weight(.bold))
            Text(Date.now.formatted(.dateTime.weekday(.wide).month().day()))
                .font(.headline)
                .foregroundStyle(.secondary)
            Text("You're up. Take it slow: the next five minutes are just for you.")
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .padding(.top, 4)
        }
        .padding(.top, 30)
        .frame(maxWidth: .infinity)
    }

    private var greetingText: String {
        let hour = Calendar.current.component(.hour, from: .now)
        switch hour {
        case 4..<12: return "Good morning"
        case 12..<17: return "Good afternoon"
        default: return "Hello"
        }
    }

    private var intentionCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Today you're looking forward to", systemImage: "heart.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.pink)
            Text(store.intention)
                .font(.title3.weight(.medium))
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.55), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var stepsCard: some View {
        VStack(spacing: 0) {
            ForEach(steps.indices, id: \.self) { i in
                let step = steps[i]
                Button {
                    if i == 2 && !done.contains(2) {
                        showBreathing = true
                    } else {
                        withAnimation(.spring) {
                            if done.contains(i) { done.remove(i) } else { done.insert(i) }
                        }
                        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                    }
                } label: {
                    HStack(alignment: .top, spacing: 14) {
                        Image(systemName: done.contains(i) ? "checkmark.circle.fill" : step.icon)
                            .font(.title2)
                            .foregroundStyle(done.contains(i) ? Color.green : Color.orange)
                            .frame(width: 32)
                            .contentTransition(.symbolEffect(.replace))
                        VStack(alignment: .leading, spacing: 3) {
                            Text(step.title)
                                .font(.headline)
                                .strikethrough(done.contains(i))
                            Text(step.detail)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .padding(16)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if i < steps.count - 1 { Divider().padding(.leading, 62) }
            }
        }
        .background(Color.white.opacity(0.55), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var finishButton: some View {
        VStack(spacing: 10) {
            Button {
                store.logWake()
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                store.intention = ""
                router.screen = .home
            } label: {
                Text(done.count == steps.count ? "Start my day ✨" : "I'm ready, start my day")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .background(Color(red: 0.3, green: 0.15, blue: 0.4), in: Capsule())
                    .foregroundStyle(.white)
            }
            Text(store.streak > 0 ? "Streak: \(store.streak) day\(store.streak == 1 ? "" : "s") · keep it going" : "Day one of your gentle-wake streak")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(.top, 6)
    }
}
