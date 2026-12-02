import SwiftUI

/// Swipe to move around the TV menus, tap to press OK.
/// The sensitivity slider sets how far the finger travels for one step.
struct TouchpadTabView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        VStack(spacing: 14) {
            Touchpad()
                .environment(\.layoutDirection, .leftToRight)

            GlassCard {
                HStack(spacing: 12) {
                    Image(systemName: "tortoise")
                        .foregroundStyle(Neon.muted)
                        .accessibilityHidden(true)
                    Slider(value: $model.sensitivity, in: 0...1) {
                        Text("Sensitivity")
                    }
                    .tint(Neon.cyan)
                    Image(systemName: "hare")
                        .foregroundStyle(Neon.muted)
                        .accessibilityHidden(true)
                }
            }

            HStack(spacing: 12) {
                Button { model.press(.back) } label: { Image(systemName: "arrow.uturn.backward") }
                    .buttonStyle(GlassKeyStyle())
                    .accessibilityLabel(Text("Back"))
                Button { model.press(.home) } label: { Image(systemName: "house") }
                    .buttonStyle(GlassKeyStyle())
                    .accessibilityLabel(Text("Home"))
                Button { model.press(.play) } label: { Image(systemName: "playpause.fill") }
                    .buttonStyle(GlassKeyStyle())
                    .accessibilityLabel(Text("Play"))
                HoldKey(key: .volumeDown) { Image(systemName: "speaker.wave.1") }
                    .accessibilityLabel(Text("Volume down"))
                HoldKey(key: .volumeUp) { Image(systemName: "speaker.wave.3") }
                    .accessibilityLabel(Text("Volume up"))
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
    }
}

private struct Touchpad: View {
    @EnvironmentObject var model: AppModel
    @State private var origin: CGPoint?
    @State private var finger: CGPoint?
    @State private var ripples: [Ripple] = []
    @State private var lastStep: SamsungKey?
    /// Recent finger positions: a fading neon trail behind the finger.
    @State private var trail: [CGPoint] = []

    struct Ripple: Identifiable {
        let id = UUID()
        let point: CGPoint
        var grown = false
    }

    /// Finger travel for one arrow step: 90 pt when slow, 24 pt when fast.
    private var stepDistance: CGFloat { 90 - 66 * CGFloat(model.sensitivity) }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .fill(Neon.panel)
                    .overlay(RoundedRectangle(cornerRadius: 30, style: .continuous).fill(Neon.glass))
                    .overlay(
                        RoundedRectangle(cornerRadius: 30, style: .continuous)
                            .stroke(finger == nil ? AnyShapeStyle(Neon.line) : AnyShapeStyle(Neon.gradient), lineWidth: 1.2)
                    )

                GridPattern()
                    .stroke(Color.white.opacity(0.035), lineWidth: 1)
                    .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))

                if finger == nil && ripples.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "hand.draw")
                            .font(.system(size: 34, weight: .light))
                            .foregroundStyle(Neon.gradient)
                        Text("Swipe to move, tap for OK")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(Neon.muted)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 20)
                    }
                    .transition(.opacity)
                }

                ForEach(ripples) { ripple in
                    Circle()
                        .stroke(Neon.cyan, lineWidth: 2)
                        .frame(width: 40, height: 40)
                        .scaleEffect(ripple.grown ? 3 : 0.6)
                        .opacity(ripple.grown ? 0 : 0.9)
                        .position(ripple.point)
                }

                Canvas { ctx, _ in
                    for (i, p) in trail.enumerated() {
                        let k = CGFloat(i + 1) / CGFloat(max(trail.count, 1))
                        let r = 4 + 10 * k
                        ctx.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
                                 with: .color((i % 2 == 0 ? Neon.cyan : Neon.magenta).opacity(0.35 * k)))
                    }
                }
                .allowsHitTesting(false)

                if let finger {
                    Circle()
                        .fill(RadialGradient(colors: [Neon.cyan.opacity(0.55), Neon.magenta.opacity(0)],
                                             center: .center, startRadius: 0, endRadius: 60))
                        .frame(width: 120, height: 120)
                        .position(finger)
                        .allowsHitTesting(false)
                }

                if let lastStep, finger != nil {
                    Image(systemName: icon(for: lastStep))
                        .font(.system(size: 28, weight: .bold))
                        .foregroundStyle(Neon.cyan)
                        .shadow(color: Neon.cyan, radius: 8)
                        .position(x: geo.size.width / 2, y: 36)
                        .transition(.scale.combined(with: .opacity))
                        .id(lastStep)
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in moved(to: value.location) }
                    .onEnded { value in ended(value) }
            )
        }
        .accessibilityElement()
        .accessibilityLabel(Text("Touchpad"))
        .accessibilityAddTraits(.allowsDirectInteraction)
    }

    private func moved(to point: CGPoint) {
        if origin == nil { origin = point }
        finger = point
        if !Motion.reduced {
            trail.append(point)
            if trail.count > 14 { trail.removeFirst(trail.count - 14) }
        }
        guard let start = origin else { return }
        let dx = point.x - start.x
        let dy = point.y - start.y
        let step = stepDistance
        // Use the dominant direction; each full step sends one arrow.
        if abs(dx) >= step && abs(dx) > abs(dy) {
            send(dx > 0 ? .right : .left)
            origin = CGPoint(x: start.x + (dx > 0 ? step : -step), y: point.y)
        } else if abs(dy) >= step && abs(dy) > abs(dx) {
            send(dy > 0 ? .down : .up)
            origin = CGPoint(x: point.x, y: start.y + (dy > 0 ? step : -step))
        }
    }

    private func ended(_ value: DragGesture.Value) {
        let travel = hypot(value.translation.width, value.translation.height)
        if travel < 10 && lastStep == nil {
            model.press(.enter)
            addRipple(at: value.location)
        }
        withAnimation(.easeOut(duration: 0.25)) {
            finger = nil
            lastStep = nil
            trail = []
        }
        origin = nil
    }

    private func send(_ key: SamsungKey) {
        model.swipe(key)
        withAnimation(.spring(response: 0.25, dampingFraction: 0.6)) { lastStep = key }
    }

    private func addRipple(at point: CGPoint) {
        let ripple = Ripple(point: point)
        ripples.append(ripple)
        withAnimation(.easeOut(duration: 0.6)) {
            if let index = ripples.firstIndex(where: { $0.id == ripple.id }) { ripples[index].grown = true }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.65) {
            ripples.removeAll { $0.id == ripple.id }
        }
    }

    private func icon(for key: SamsungKey) -> String {
        switch key {
        case .up: return "chevron.up"
        case .down: return "chevron.down"
        case .left: return "chevron.left"
        default: return "chevron.right"
        }
    }
}

/// Faint dot grid that makes the pad read as a surface.
private struct GridPattern: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let gap: CGFloat = 28
        var x = gap
        while x < rect.width {
            path.move(to: CGPoint(x: x, y: 0))
            path.addLine(to: CGPoint(x: x, y: rect.height))
            x += gap
        }
        var y = gap
        while y < rect.height {
            path.move(to: CGPoint(x: 0, y: y))
            path.addLine(to: CGPoint(x: rect.width, y: y))
            y += gap
        }
        return path
    }
}
