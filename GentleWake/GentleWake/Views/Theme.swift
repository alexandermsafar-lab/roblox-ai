import SwiftUI

enum Theme {
    static let night = Color(red: 0.04, green: 0.04, blue: 0.09)
    static let card = Color.white.opacity(0.06)
    static let dawn = LinearGradient(
        colors: [Color(red: 0.08, green: 0.06, blue: 0.20), Color(red: 0.45, green: 0.16, blue: 0.22), Color(red: 0.98, green: 0.55, blue: 0.25)],
        startPoint: .top,
        endPoint: .bottom
    )

    /// Colors of a real sunrise, from night to warm daylight.
    private static let sunriseStops: [(Double, (Double, Double, Double))] = [
        (0.00, (0.00, 0.00, 0.00)),
        (0.20, (0.16, 0.02, 0.04)),
        (0.45, (0.55, 0.12, 0.06)),
        (0.65, (0.92, 0.42, 0.14)),
        (0.85, (1.00, 0.72, 0.38)),
        (1.00, (1.00, 0.92, 0.78)),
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
        return Color(red: 1, green: 0.92, blue: 0.78)
    }
}

struct Card<Content: View>: View {
    var title: String
    var icon: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(title, systemImage: icon)
                .font(.headline)
                .foregroundStyle(.orange)
            content
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}
