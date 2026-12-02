import SwiftUI

/// Main remote: power and source, D-pad, back/home/menu, volume and channel rockers.
struct RemoteTabView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        GeometryReader { geo in
            let compact = geo.size.height < 560
            let pad = min(geo.size.width * 0.7, geo.size.height * (compact ? 0.4 : 0.44), 300)
            let key: CGFloat = compact ? 46 : 54

            VStack(spacing: compact ? 12 : 18) {
                HStack(spacing: 12) {
                    Button { model.press(.power) } label: { Image(systemName: "power") }
                        .buttonStyle(GlassKeyStyle(glow: Neon.magenta, height: key))
                        .foregroundStyle(Neon.magenta)
                        .accessibilityLabel(Text("Power"))
                    Button { model.press(.source) } label: { Label("Source", systemImage: "rectangle.on.rectangle").labelStyle(.iconOnly) }
                        .buttonStyle(GlassKeyStyle(height: key))
                        .accessibilityLabel(Text("Source"))
                    Button { model.press(.menu) } label: { Image(systemName: "line.3.horizontal") }
                        .buttonStyle(GlassKeyStyle(height: key))
                        .accessibilityLabel(Text("Menu"))
                    Button { model.press(.mute) } label: { Image(systemName: "speaker.slash") }
                        .buttonStyle(GlassKeyStyle(height: key))
                        .accessibilityLabel(Text("Mute"))
                }

                DPad(size: pad)
                    .frame(maxWidth: .infinity)

                HStack(spacing: 12) {
                    Button { model.press(.back) } label: { Image(systemName: "arrow.uturn.backward") }
                        .buttonStyle(GlassKeyStyle(height: key))
                        .accessibilityLabel(Text("Back"))
                    Button { model.press(.home) } label: { Image(systemName: "house") }
                        .buttonStyle(GlassKeyStyle(height: key))
                        .accessibilityLabel(Text("Home"))
                    Button { model.press(.exit) } label: { Image(systemName: "xmark") }
                        .buttonStyle(GlassKeyStyle(height: key))
                        .accessibilityLabel(Text("Exit"))
                }

                HStack(spacing: 12) {
                    Rocker(up: .volumeUp, down: .volumeDown, title: "VOL", upIcon: "plus", downIcon: "minus", height: key)
                    VStack(spacing: 12) {
                        Button { model.press(.play) } label: { Image(systemName: "play.fill") }
                            .buttonStyle(GlassKeyStyle(height: key))
                            .accessibilityLabel(Text("Play"))
                        Button { model.press(.pause) } label: { Image(systemName: "pause.fill") }
                            .buttonStyle(GlassKeyStyle(height: key))
                            .accessibilityLabel(Text("Pause"))
                    }
                    Rocker(up: .channelUp, down: .channelDown, title: "CH", upIcon: "chevron.up", downIcon: "chevron.down", height: key)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, compact ? 8 : 14)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

/// Round pad with four arrows and OK in the middle. Arrows repeat while held.
struct DPad: View {
    let size: CGFloat
    @EnvironmentObject var model: AppModel

    var body: some View {
        let arrow = size * 0.27
        ZStack {
            Circle()
                .fill(Neon.panel)
                .overlay(Circle().fill(Neon.glass))
                .overlay(SpinningBorder(shape: Circle(), lineWidth: 1.4, period: 8).opacity(0.75))
                .shadow(color: Neon.cyan.opacity(0.2), radius: 26)
            // Faint inner ring that gives the pad some depth.
            Circle()
                .stroke(Neon.line, lineWidth: 1)
                .frame(width: size * 0.62, height: size * 0.62)

            arrowKey(.up, "chevron.up", arrow).offset(y: -size * 0.34)
            arrowKey(.down, "chevron.down", arrow).offset(y: size * 0.34)
            arrowKey(.left, "chevron.left", arrow).offset(x: -size * 0.34)
            arrowKey(.right, "chevron.right", arrow).offset(x: size * 0.34)

            Button { model.press(.enter) } label: {
                Text(verbatim: "OK")
                    .font(.system(size: size * 0.1, weight: .bold, design: .rounded))
                    .foregroundStyle(Neon.ink)
                    .frame(width: size * 0.36, height: size * 0.36)
                    .background(
                        Circle()
                            .fill(RadialGradient(colors: [Neon.cyan.opacity(0.32), Neon.magenta.opacity(0.18)],
                                                 center: .center, startRadius: 0, endRadius: size * 0.2))
                            .overlay(Circle().stroke(Neon.cyan.opacity(0.8), lineWidth: 1.5))
                    )
                    .shadow(color: Neon.cyan.opacity(0.45), radius: 14)
            }
            .buttonStyle(SqueezeStyle())
            .accessibilityLabel(Text("OK"))
        }
        .frame(width: size, height: size)
        // Arrows match the TV, not the reading direction (Arabic, Hebrew).
        .environment(\.layoutDirection, .leftToRight)
    }

    private func arrowKey(_ key: SamsungKey, _ icon: String, _ side: CGFloat) -> some View {
        HoldKey(key: key, cornerRadius: side / 2, height: side) {
            Image(systemName: icon).font(.system(size: side * 0.36, weight: .semibold))
        }
        .frame(width: side, height: side)
        .accessibilityLabel(Text(LocalizedStringKey(accessibilityName(key))))
    }

    private func accessibilityName(_ key: SamsungKey) -> String {
        switch key {
        case .up: return "Up"
        case .down: return "Down"
        case .left: return "Left"
        default: return "Right"
        }
    }
}

/// Only scales the label on press; used where the label draws its own background.
struct SqueezeStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.9 : 1)
            .brightness(configuration.isPressed ? 0.15 : 0)
            .animation(.spring(response: 0.25, dampingFraction: 0.5), value: configuration.isPressed)
    }
}

/// Tall capsule with + and − keys, like on a real remote.
struct Rocker: View {
    let up: SamsungKey
    let down: SamsungKey
    let title: String
    let upIcon: String
    let downIcon: String
    let height: CGFloat

    var body: some View {
        VStack(spacing: 0) {
            HoldKey(key: up, cornerRadius: 22, height: height) { Image(systemName: upIcon) }
            Text(title)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(Neon.muted)
                .padding(.vertical, 4)
                .accessibilityHidden(true)
            HoldKey(key: down, cornerRadius: 22, height: height) { Image(systemName: downIcon) }
        }
        .accessibilityElement(children: .contain)
    }
}
