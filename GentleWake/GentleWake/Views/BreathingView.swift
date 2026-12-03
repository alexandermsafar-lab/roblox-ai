import SwiftUI

/// Four rounds of calm-but-energising breathing (in 4s, hold 2s, out 6s),
/// guided by an expanding circle and soft haptics, so you can follow it
/// with your eyes half closed.
struct BreathingView: View {
    var onFinish: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var scale: CGFloat = 0.45
    @State private var instruction = "Get comfortable"
    @State private var round = 0
    @State private var finished = false

    private let rounds = 4

    var body: some View {
        VStack(spacing: 40) {
            Text(finished ? "Nicely done" : "Round \(max(round, 1)) of \(rounds)")
                .font(.headline)
                .foregroundStyle(.secondary)

            ZStack {
                Circle()
                    .fill(RadialGradient(colors: [.orange.opacity(0.9), .pink.opacity(0.5), .clear], center: .center, startRadius: 10, endRadius: 170))
                    .frame(width: 320, height: 320)
                    .scaleEffect(scale)
                Text(instruction)
                    .font(.system(.title, design: .rounded).weight(.medium))
                    .foregroundStyle(.white)
                    .contentTransition(.opacity)
            }
            .frame(height: 340)

            Button(finished ? "Done" : "Skip") {
                onFinish()
                dismiss()
            }
            .font(.headline)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(red: 0.12, green: 0.08, blue: 0.2).ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .task { await breathe() }
    }

    private func breathe() async {
        let soft = UIImpactFeedbackGenerator(style: .soft)
        try? await Task.sleep(for: .seconds(1.5))

        for r in 1...rounds {
            guard !Task.isCancelled else { return }
            round = r

            soft.impactOccurred(intensity: 0.7)
            withAnimation(.easeInOut(duration: 0.3)) { instruction = "Breathe in" }
            withAnimation(.easeInOut(duration: 4)) { scale = 1 }
            try? await Task.sleep(for: .seconds(4))

            withAnimation(.easeInOut(duration: 0.3)) { instruction = "Hold" }
            try? await Task.sleep(for: .seconds(2))

            soft.impactOccurred(intensity: 0.4)
            withAnimation(.easeInOut(duration: 0.3)) { instruction = "Breathe out" }
            withAnimation(.easeInOut(duration: 6)) { scale = 0.45 }
            try? await Task.sleep(for: .seconds(6))
        }

        guard !Task.isCancelled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        withAnimation { instruction = "☀️"; finished = true }
    }
}
