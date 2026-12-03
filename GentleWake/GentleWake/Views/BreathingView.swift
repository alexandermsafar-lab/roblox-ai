import SwiftUI

/// Four slow breaths (in 4s, hold 2s, out 6s), guided by a softly growing
/// glow and gentle haptics. With Reduce Motion the glow fades instead of growing.
struct BreathingView: View {
    var onFinish: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var expanded = false
    @State private var instruction = "Get comfortable"
    @State private var round = 0
    @State private var finished = false

    private let rounds = 4

    var body: some View {
        VStack(spacing: Theme.Space.xl) {
            Text(finished ? "Nicely done." : "Breath \(max(round, 1)) of \(rounds)")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Theme.warmGrey)

            ZStack {
                Circle()
                    .fill(RadialGradient(
                        colors: [Theme.amber.opacity(0.75), Theme.ember.opacity(0.3), .clear],
                        center: .center, startRadius: 10, endRadius: 170
                    ))
                    .frame(width: 320, height: 320)
                    .scaleEffect(reduceMotion ? 0.9 : (expanded ? 1 : 0.5))
                    .opacity(reduceMotion ? (expanded ? 1 : 0.35) : 1)
                Text(instruction)
                    .font(.system(.title2, design: .rounded).weight(.medium))
                    .foregroundStyle(Theme.ivory)
                    .contentTransition(.opacity)
            }
            .frame(height: 340)
            .accessibilityElement(children: .combine)

            Button(finished ? "Done" : "Skip") {
                onFinish()
                dismiss()
            }
            .font(.gwButton)
            .frame(minWidth: 96, minHeight: 44)
        }
        .padding(Theme.margin)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.backdrop)
        .task { await breathe() }
    }

    private func breathe() async {
        let soft = UIImpactFeedbackGenerator(style: .soft)
        try? await Task.sleep(for: .seconds(1.5))

        for r in 1...rounds {
            guard !Task.isCancelled else { return }
            round = r

            soft.impactOccurred(intensity: 0.6)
            withAnimation(Theme.Motion.small) { instruction = "Breathe in" }
            withAnimation(.easeInOut(duration: 4)) { expanded = true }
            try? await Task.sleep(for: .seconds(4))

            withAnimation(Theme.Motion.small) { instruction = "Hold" }
            try? await Task.sleep(for: .seconds(2))

            soft.impactOccurred(intensity: 0.35)
            withAnimation(Theme.Motion.small) { instruction = "Breathe out" }
            withAnimation(.easeInOut(duration: 6)) { expanded = false }
            try? await Task.sleep(for: .seconds(6))
        }

        guard !Task.isCancelled else { return }
        withAnimation(Theme.Motion.screen) {
            instruction = "Good."
            finished = true
        }
    }
}
