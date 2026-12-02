import SwiftUI

/// Neon colour chosen in Settings. The main screen is rebuilt when it changes.
enum Accent: String, CaseIterable, Identifiable {
    case cyan, mint, violet, gold
    var id: String { rawValue }

    static var current: Accent {
        Accent(rawValue: UserDefaults.standard.string(forKey: "accent") ?? "") ?? .cyan
    }

    var color: Color {
        switch self {
        case .cyan: return Color(red: 0.0, green: 0.9, blue: 1.0)        // #00E5FF
        case .mint: return Color(red: 0.2, green: 1.0, blue: 0.62)
        case .violet: return Color(red: 0.6, green: 0.45, blue: 1.0)
        case .gold: return Color(red: 1.0, green: 0.8, blue: 0.3)
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .cyan: return "Cyan"
        case .mint: return "Mint"
        case .violet: return "Violet"
        case .gold: return "Gold"
        }
    }
}

/// Dark neon palette. The same colours are used for the App Store screenshots.
enum Neon {
    static let base = Color(red: 0.02, green: 0.024, blue: 0.04)          // #05060A
    /// Main accent; cyan by default, can be changed in Settings.
    static var cyan: Color { Accent.current.color }
    static let magenta = Color(red: 1.0, green: 0.17, blue: 0.84)        // #FF2BD6
    static let violet = Color(red: 0.5, green: 0.34, blue: 1.0)
    static let ink = Color(red: 0.94, green: 0.96, blue: 1.0)
    static let muted = Color(red: 0.55, green: 0.59, blue: 0.69)
    static let panel = Color(red: 0.07, green: 0.08, blue: 0.13).opacity(0.82)
    static let glass = Color.white.opacity(0.05)
    static let line = Color.white.opacity(0.09)
    static let danger = Color(red: 1.0, green: 0.3, blue: 0.4)
    static let ok = Color(red: 0.25, green: 1.0, blue: 0.6)

    static var gradient: LinearGradient {
        LinearGradient(colors: [cyan, magenta], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

/// Reduced motion: the "Reduce motion" switch in Settings (off by default).
/// The system setting is not used here, so the app keeps its animations unless
/// the person turns them down in the app itself.
enum Motion {
    static var reduced: Bool { UserDefaults.standard.bool(forKey: "reduceMotion") }
}

/// Seconds since the app started, for animations drawn from a TimelineView.
/// Looping animations are computed from the clock instead of `repeatForever`,
/// which SwiftUI sometimes drops inside sheets and page views.
enum Clock {
    static let start = Date()
    static func t(_ date: Date) -> Double { date.timeIntervalSince(start) }
}

/// Night background with three slowly drifting neon glows and faint stars.
/// Radial gradients instead of blurred shapes keep it cheap to draw.
struct NeonBackground: View {
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: Motion.reduced)) { context in
            let t = Motion.reduced ? 0 : Clock.t(context.date)
            Neon.base
                .overlay {
                    ZStack {
                        glow(Neon.magenta.opacity(0.30), size: 720)
                            .offset(x: -100 + 60 * sin(t / 6), y: -300 + 50 * cos(t / 7))
                        glow(Neon.cyan.opacity(0.24), size: 680)
                            .offset(x: 120 + 60 * cos(t / 5.5), y: 310 + 45 * sin(t / 6.5))
                        glow(Neon.violet.opacity(0.16), size: 520)
                            .offset(x: 160 * sin(t / 9), y: 40 * cos(t / 8))
                        Stars(t: t)
                    }
                }
                .clipped()
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func glow(_ color: Color, size: CGFloat) -> some View {
        Circle()
            .fill(RadialGradient(colors: [color, color.opacity(0)], center: .center, startRadius: 0, endRadius: size / 2))
            .frame(width: size, height: size)
    }
}

/// A few twinkling dots, placed the same way on every launch.
private struct Stars: View {
    let t: Double
    private static let points: [(x: CGFloat, y: CGFloat, phase: Double, size: CGFloat)] = (0..<26).map { i in
        let a = Double(i) * 12.9898, b = Double(i) * 78.233
        let x = CGFloat((sin(a) * 43758.5453).truncatingRemainder(dividingBy: 1)).magnitude
        let y = CGFloat((sin(b) * 12345.6789).truncatingRemainder(dividingBy: 1)).magnitude
        return (x, y, Double(i) * 0.7, i % 5 == 0 ? 2.2 : 1.4)
    }

    var body: some View {
        Canvas { ctx, size in
            for p in Self.points {
                let alpha = 0.15 + 0.35 * (0.5 + 0.5 * sin(t * 1.3 + p.phase))
                let rect = CGRect(x: p.x * size.width, y: p.y * size.height, width: p.size, height: p.size)
                ctx.fill(Path(ellipseIn: rect), with: .color(.white.opacity(alpha)))
            }
        }
    }
}

/// Glass surface of a key. `pressed` lights it up with a springy squeeze.
struct GlassSurface: View {
    var pressed: Bool
    var glow: Color = Neon.cyan
    var cornerRadius: CGFloat = 18

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(Neon.panel)
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(pressed ? glow.opacity(0.16) : Neon.glass)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(pressed ? glow : Neon.line, lineWidth: pressed ? 1.5 : 1)
            )
            .shadow(color: glow.opacity(pressed ? 0.65 : 0), radius: pressed ? 14 : 0)
    }
}

/// Standard button look for keys that don't need holding.
struct GlassKeyStyle: ButtonStyle {
    var glow: Color = Neon.cyan
    var cornerRadius: CGFloat = 18
    var height: CGFloat = 52

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 19, weight: .medium))
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .padding(.horizontal, 6)
            .foregroundStyle(configuration.isPressed ? glow : Neon.ink)
            .frame(maxWidth: .infinity, minHeight: max(44, height))
            .background(GlassSurface(pressed: configuration.isPressed, glow: glow, cornerRadius: cornerRadius))
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.55), value: configuration.isPressed)
    }
}

/// Big filled call-to-action button.
struct NeonButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .semibold, design: .rounded))
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, 16)
            .foregroundStyle(Neon.base)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(Capsule().fill(Neon.gradient))
            .overlay(Shine().clipShape(Capsule()).allowsHitTesting(false))
            .shadow(color: Neon.cyan.opacity(configuration.isPressed ? 0.2 : 0.45), radius: 18)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

/// A key that sends Click on a tap, and Press/Release while held so the TV
/// repeats it (volume, arrows). Built on a drag gesture with zero distance,
/// so press and release are both visible.
struct HoldKey<Content: View>: View {
    let key: SamsungKey
    var glow: Color = Neon.cyan
    var cornerRadius: CGFloat = 18
    var height: CGFloat = 52
    @ViewBuilder var label: Content

    @EnvironmentObject var model: AppModel
    @State private var pressed = false
    @State private var held = false
    @State private var holdTimer: DispatchWorkItem?

    init(key: SamsungKey, glow: Color = Neon.cyan, cornerRadius: CGFloat = 18, height: CGFloat = 52,
         @ViewBuilder label: () -> Content) {
        self.key = key
        self.glow = glow
        self.cornerRadius = cornerRadius
        self.height = height
        self.label = label()
    }

    var body: some View {
        label
            .font(.system(size: 19, weight: .medium))
            .foregroundStyle(pressed ? glow : Neon.ink)
            .frame(maxWidth: .infinity, minHeight: max(44, height))
            .background(GlassSurface(pressed: pressed, glow: glow, cornerRadius: cornerRadius))
            .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .scaleEffect(pressed ? 0.92 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.55), value: pressed)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in begin() }
                    .onEnded { _ in end() }
            )
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { model.press(key) }
    }

    private func begin() {
        guard !pressed else { return }
        pressed = true
        let work = DispatchWorkItem {
            held = true
            model.hold(key, began: true)
        }
        holdTimer = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
    }

    private func end() {
        holdTimer?.cancel()
        if held { model.hold(key, began: false) } else { model.press(key) }
        held = false
        pressed = false
    }
}

/// Pulsing status dot.
struct PulseDot: View {
    var color: Color

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: Motion.reduced)) { context in
            let wave = Motion.reduced ? 0 : (Clock.t(context.date).truncatingRemainder(dividingBy: 1.6)) / 1.6
            ZStack {
                Circle()
                    .stroke(color.opacity(0.7 * (1 - wave)), lineWidth: 1.5)
                    .frame(width: 9, height: 9)
                    .scaleEffect(1 + wave * 1.6)
                Circle()
                    .fill(color)
                    .frame(width: 9, height: 9)
                    .shadow(color: color, radius: 6)
            }
        }
        .frame(width: 24, height: 24)
        .animation(.easeInOut(duration: 0.4), value: color)
    }
}

/// A soft light band that sweeps across a surface every few seconds.
struct Shine: View {
    var period: Double = 3.5

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: Motion.reduced)) { context in
            let p = Motion.reduced ? -1 : (Clock.t(context.date).truncatingRemainder(dividingBy: period)) / period
            GeometryReader { geo in
                LinearGradient(colors: [.white.opacity(0), .white.opacity(0.35), .white.opacity(0)],
                               startPoint: .leading, endPoint: .trailing)
                    .frame(width: geo.size.width * 0.35)
                    .rotationEffect(.degrees(20))
                    .offset(x: -geo.size.width * 0.5 + p * geo.size.width * 2.2)
            }
        }
    }
}

/// A neon ring whose gradient slowly turns around the shape.
struct SpinningBorder<S: InsettableShape>: View {
    let shape: S
    var lineWidth: CGFloat = 1.5
    var period: Double = 6

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: Motion.reduced)) { context in
            let angle = Motion.reduced ? 0 : Clock.t(context.date) / period * 360
            shape
                .strokeBorder(
                    AngularGradient(colors: [Neon.cyan, Neon.magenta, Neon.violet, Neon.cyan],
                                    center: .center, angle: .degrees(angle)),
                    lineWidth: lineWidth)
        }
    }
}

struct SectionLabel: View {
    let text: LocalizedStringKey
    var body: some View {
        Text(text)
            .font(.system(size: 13, weight: .semibold))
            .textCase(.uppercase)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .foregroundStyle(Neon.muted)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct GlassCard<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(14)
            .background(GlassSurface(pressed: false, cornerRadius: 22))
    }
}
