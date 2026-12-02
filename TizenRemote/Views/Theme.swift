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

/// Reduced motion: the switch in Settings or the system accessibility setting.
enum Motion {
    static var reduced: Bool {
        UserDefaults.standard.bool(forKey: "reduceMotion") || UIAccessibility.isReduceMotionEnabled
    }
}

/// Night background with two slowly drifting neon glows.
/// Radial gradients instead of blurred shapes keep it cheap to draw.
struct NeonBackground: View {
    @State private var drift = false

    var body: some View {
        Neon.base
            .overlay {
                ZStack {
                    glow(Neon.magenta.opacity(0.28), size: 720)
                        .offset(x: drift ? -130 : -70, y: drift ? -330 : -270)
                    glow(Neon.cyan.opacity(0.22), size: 680)
                        .offset(x: drift ? 150 : 90, y: drift ? 280 : 340)
                }
            }
            .clipped()
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .onAppear {
                guard !Motion.reduced else { return }
                withAnimation(.easeInOut(duration: 10).repeatForever(autoreverses: true)) { drift = true }
            }
    }

    private func glow(_ color: Color, size: CGFloat) -> some View {
        Circle()
            .fill(RadialGradient(colors: [color, color.opacity(0)], center: .center, startRadius: 0, endRadius: size / 2))
            .frame(width: size, height: size)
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
            .foregroundStyle(Neon.base)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(Capsule().fill(Neon.gradient))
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
    @State private var pulse = false

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: 9, height: 9)
            .shadow(color: color, radius: 6)
            .scaleEffect(pulse ? 0.75 : 1)
            .opacity(pulse ? 0.45 : 1)
            .onAppear {
                guard !Motion.reduced else { return }
                withAnimation(.easeInOut(duration: 1).repeatForever(autoreverses: true)) { pulse = true }
            }
    }
}

struct SectionLabel: View {
    let text: LocalizedStringKey
    var body: some View {
        Text(text)
            .font(.system(size: 13, weight: .semibold))
            .textCase(.uppercase)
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
