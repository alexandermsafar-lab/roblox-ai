import SwiftUI

/// Dark-only, warm palette: embers and candlelight on near-black.
enum Theme {
    static let night = Color(red: 0.07, green: 0.05, blue: 0.06)
    static let card = Color(red: 1.0, green: 0.82, blue: 0.68).opacity(0.065)
    static let amber = Color(red: 1.00, green: 0.64, blue: 0.30)
    static let ember = Color(red: 0.93, green: 0.42, blue: 0.24)
    static let rose = Color(red: 0.92, green: 0.48, blue: 0.50)
    static let plum = Color(red: 0.30, green: 0.13, blue: 0.22)
    static let cream = Color(red: 1.00, green: 0.93, blue: 0.84)
    static let sage = Color(red: 0.66, green: 0.80, blue: 0.56)
    static let ink = Color(red: 0.16, green: 0.06, blue: 0.08)

    static let dawn = LinearGradient(
        colors: [plum, Color(red: 0.55, green: 0.20, blue: 0.20), ember],
        startPoint: .top,
        endPoint: .bottom
    )

    static let warmButton = LinearGradient(colors: [amber, ember], startPoint: .leading, endPoint: .trailing)

    /// Sunrise from black to warm amber (it never turns cold white).
    private static let sunriseStops: [(Double, (Double, Double, Double))] = [
        (0.00, (0.00, 0.00, 0.00)),
        (0.20, (0.14, 0.02, 0.04)),
        (0.45, (0.48, 0.10, 0.07)),
        (0.70, (0.85, 0.36, 0.14)),
        (1.00, (1.00, 0.62, 0.32)),
    ]

    static func sunriseColor(_ progress: Double) -> Color {
        let p = max(0, min(1, progress))
        for i in 1..<sunriseStops.count where p <= sunriseStops[i].0 {
            let (p0, c0) = sunriseStops[i - 1]
            let (p1, c1) = sunriseStops[i]
            let t = (p - p0) / (p1 - p0)
            return Color(
                red: c0.0 + (c1.0 - c0.0) * t,
                green: c0.1 + (c1.1 - c0.1) * t,
                blue: c0.2 + (c1.2 - c0.2) * t
            )
        }
        return Color(red: 1, green: 0.62, blue: 0.32)
    }
}

struct Card<Content: View>: View {
    var title: String
    var icon: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(title, systemImage: icon)
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(Theme.amber)
            content
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

/// "I'm awake" has to be held for a couple of seconds, so a half-asleep tap
/// can't switch Claude off.
struct HoldToConfirmButton: View {
    var title: String
    var icon: String
    var tint: Color
    var duration: Double = 2
    var action: () -> Void

    @State private var progress: CGFloat = 0
    @State private var holding = false
    @State private var completed = false

    var body: some View {
        VStack(spacing: 10) {
            Label(title, systemImage: icon)
                .font(.system(.title3, design: .rounded).weight(.semibold))
                .padding(.horizontal, 38)
                .padding(.vertical, 18)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(
                    Capsule()
                        .trim(from: 0, to: progress)
                        .stroke(tint, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                )
                .scaleEffect(holding ? 0.96 : 1)
                .animation(.easeOut(duration: 0.2), value: holding)
                .onLongPressGesture(minimumDuration: duration, maximumDistance: 50) {
                    completed = true
                    action()
                } onPressingChanged: { pressing in
                    holding = pressing
                    if pressing {
                        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                        withAnimation(.linear(duration: duration)) { progress = 1 }
                    } else if !completed {
                        withAnimation(.easeOut(duration: 0.3)) { progress = 0 }
                    }
                }
            Text("Press and hold")
                .font(.caption)
                .opacity(0.7)
        }
        .foregroundStyle(tint)
    }
}
