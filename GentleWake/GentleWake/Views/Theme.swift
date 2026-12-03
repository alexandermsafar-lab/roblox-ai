import SwiftUI

// MARK: - Design tokens
//
// "Wake gently. Begin beautifully."
// A dark bedroom slowly lit by a warm sunrise. Near-black, never glaring white.

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

enum Theme {
    // Palette
    static let night = Color(hex: 0x0B090C)      // main background
    static let surface = Color(hex: 0x171219)    // cards, secondary surfaces
    static let plum = Color(hex: 0x2A1B2C)       // depth, subtle gradients
    static let ivory = Color(hex: 0xF3ECE7)      // main text
    static let cream = Color(hex: 0xBFB1AC)      // secondary text
    static let warmGrey = Color(hex: 0xA99A96)   // supporting labels
    static let amber = Color(hex: 0xE9B56B)      // primary highlight
    static let ember = Color(hex: 0xD97757)      // sunrise transitions
    static let rose = Color(hex: 0xC98591)       // night accents
    static let ink = Color(hex: 0x1C1214)        // text on amber / daylight

    // 8-point spacing
    enum Space {
        static let xs: CGFloat = 8
        static let s: CGFloat = 16
        static let m: CGFloat = 24
        static let l: CGFloat = 32
        static let xl: CGFloat = 48
    }

    static let margin: CGFloat = 24
    static let radius: CGFloat = 20

    // Motion: ease-in-out only, no bounce.
    enum Motion {
        static let press = Animation.easeInOut(duration: 0.2)
        static let small = Animation.easeInOut(duration: 0.25)
        static let screen = Animation.easeInOut(duration: 0.5)
        static let appear = Animation.easeInOut(duration: 0.7)
    }

    /// Quiet atmospheric backdrop used by the daytime screens.
    static var backdrop: some View {
        ZStack {
            night
            RadialGradient(colors: [plum.opacity(0.7), .clear], center: .top, startRadius: 0, endRadius: 520)
        }
        .ignoresSafeArea()
    }

    // Sunrise: Night → Ember → Burnt orange → Warm amber → Morning.
    private static let sunriseStops: [(Double, (Double, Double, Double))] = [
        (0.00, (0.000, 0.000, 0.000)),
        (0.25, (0.180, 0.055, 0.060)),  // ember glow
        (0.50, (0.520, 0.200, 0.110)),  // burnt orange
        (0.75, (0.800, 0.470, 0.250)),  // warm amber
        (1.00, (0.914, 0.710, 0.420)),  // morning (#E9B56B)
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
        return amber
    }

    static func smoothstep(_ edge0: Double, _ edge1: Double, _ x: Double) -> Double {
        let t = max(0, min(1, (x - edge0) / (edge1 - edge0)))
        return t * t * (3 - 2 * t)
    }
}

// MARK: - Typography

extension Font {
    static let gwHeading = Font.system(.title, design: .rounded).weight(.semibold)        // ~28 pt
    static let gwSection = Font.system(.title3, design: .rounded).weight(.semibold)       // ~20 pt
    static let gwButton = Font.system(.headline, design: .rounded).weight(.semibold)
    /// The evening note reads like a handwritten card.
    static let gwNote = Font.system(.title3, design: .serif).italic()
}

/// The big clock: rounded, regular weight (never thin), scales with Dynamic Type.
struct ClockText: View {
    var date: Date
    var color: Color
    @ScaledMetric(relativeTo: .largeTitle) private var size: CGFloat = 72

    var body: some View {
        Text(date.formatted(date: .omitted, time: .shortened))
            .font(.system(size: size, weight: .regular, design: .rounded))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .foregroundStyle(color)
            .accessibilityLabel(Text("Time: \(date.formatted(date: .omitted, time: .shortened))"))
    }
}

// MARK: - Components

/// The one obvious primary action on a screen.
struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.gwButton)
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(
                LinearGradient(colors: [Theme.amber, Color(hex: 0xE3A066)], startPoint: .leading, endPoint: .trailing),
                in: RoundedRectangle(cornerRadius: 18, style: .continuous)
            )
            .brightness(configuration.isPressed ? -0.06 : 0)
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(Theme.Motion.press, value: configuration.isPressed)
    }
}

extension View {
    /// A subtly raised warm surface.
    func surfaceCard(padding: CGFloat = Theme.Space.m) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
    }
}

/// "I'm awake": a continuous two-second hold so a half-asleep tap can't switch
/// Claude off. With VoiceOver or Switch Control it becomes a normal button.
struct HoldToConfirmButton: View {
    var title: String
    var captionColor: Color = Theme.ivory.opacity(0.75)
    var duration: Double = 2
    var action: () -> Void

    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilitySwitchControlEnabled) private var switchControl

    @State private var progress: CGFloat = 0
    @State private var holding = false
    @State private var completed = false
    @State private var confirmations = 0

    private var assistive: Bool { voiceOver || switchControl }

    var body: some View {
        VStack(spacing: Theme.Space.xs + 4) {
            if assistive {
                Button(action: confirm) { label }
                    .buttonStyle(.plain)
            } else {
                label
                    .onLongPressGesture(minimumDuration: duration, maximumDistance: 60) {
                        confirm()
                    } onPressingChanged: { pressing in
                        holding = pressing
                        if pressing {
                            withAnimation(.linear(duration: duration)) { progress = 1 }
                        } else if !completed {
                            withAnimation(.easeOut(duration: 0.35)) { progress = 0 }
                        }
                    }
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { confirm() }
            }

            Text(assistive ? "Double-tap to confirm" : "Hold for 2 seconds")
                .font(.footnote.weight(.medium))
                .foregroundStyle(captionColor)
        }
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.5), trigger: holding) { _, new in new }
        .sensoryFeedback(.success, trigger: confirmations)
    }

    private var label: some View {
        Text(title)
            .font(.system(.title3, design: .rounded).weight(.semibold))
            .foregroundStyle(Theme.ivory)
            .frame(minWidth: 220, minHeight: 60)
            .padding(.horizontal, Theme.Space.l)
            .glassEffect(.regular.tint(Theme.night.opacity(holding ? 0.35 : 0.55)), in: Capsule())
            .overlay(
                Capsule()
                    .trim(from: 0, to: progress)
                    .stroke(Theme.amber, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .padding(1.5)
            )
            .brightness(holding ? 0.08 : 0)
            .animation(Theme.Motion.press, value: holding)
            .contentShape(Capsule())
            .accessibilityLabel(Text(title))
    }

    private func confirm() {
        guard !completed else { return }
        completed = true
        progress = 1
        confirmations += 1
        Sfx.complete.play()
        action()
    }
}
