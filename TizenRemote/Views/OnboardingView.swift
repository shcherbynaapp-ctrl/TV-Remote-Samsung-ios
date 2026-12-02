import SwiftUI

/// First-launch tutorial: seven short pages with live illustrations, and one
/// page where the person can try the touchpad. Ends with the TV search.
/// It can be replayed from Settings.
struct OnboardingView: View {
    @EnvironmentObject var model: AppModel
    @State private var page = 0

    private struct Page {
        let art: PageArt
        let title: LocalizedStringKey
        let text: LocalizedStringKey
    }

    private let pages: [Page] = [
        Page(art: .hero,
             title: "Your TV, in your pocket",
             text: "A fast remote for Samsung Smart TVs with Tizen. Buttons, touchpad, apps and typing."),
        Page(art: .wifi,
             title: "Same Wi-Fi, no setup",
             text: "Keep your iPhone and TV on the same Wi-Fi. The app finds the TV by itself. Allow local network access when iOS asks."),
        Page(art: .allow,
             title: "Allow once on the TV",
             text: "The first time, your TV asks whether to allow “TV Remote”. Select Allow with the TV’s remote and you’re set."),
        Page(art: .dpad,
             title: "A real remote",
             text: "Arrows, OK, back, home, volume and channels. Hold an arrow or volume to repeat it. The iPhone’s side buttons change the TV volume too."),
        Page(art: .touchpad,
             title: "Try the touchpad",
             text: "Swipe on the pad below to move, tap for OK. Each swipe is one step on the TV; the slider on the Touchpad tab sets the speed."),
        Page(art: .typing,
             title: "Type with your iPhone",
             text: "Open a search on the TV, for example in YouTube. The iPhone keyboard appears by itself: type and press Send."),
        Page(art: .tips,
             title: "Little extras",
             text: "Pin favourite apps, rename your TVs, shake to mute and pick a neon colour. Everything is in Settings, together with help and this tutorial.")
    ]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(verbatim: "\(page + 1)/\(pages.count)")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(Neon.muted)
                    .contentTransition(.numericText())
                    .animation(.spring(), value: page)
                Spacer()
                if page < pages.count - 1 {
                    Button("Skip") { finish() }
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Neon.muted)
                        .frame(minHeight: 44)
                }
            }
            .padding(.horizontal, 22)
            .frame(height: 50)

            TabView(selection: $page) {
                ForEach(pages.indices, id: \.self) { index in
                    PageView(art: pages[index].art, title: pages[index].title, text: pages[index].text,
                             active: page == index)
                        .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            HStack(spacing: 8) {
                ForEach(pages.indices, id: \.self) { index in
                    Capsule()
                        .fill(index == page ? AnyShapeStyle(Neon.gradient) : AnyShapeStyle(Neon.line))
                        .frame(width: index == page ? 26 : 8, height: 8)
                }
            }
            .animation(.spring(response: 0.4, dampingFraction: 0.7), value: page)
            .padding(.bottom, 20)

            Button {
                Haptics.tap()
                if page < pages.count - 1 {
                    withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) { page += 1 }
                } else {
                    finish()
                }
            } label: {
                Text(page < pages.count - 1 ? LocalizedStringKey("Continue") : LocalizedStringKey("Find my TV"))
            }
            .buttonStyle(NeonButtonStyle())
            .padding(.horizontal, 24)
            .padding(.bottom, 20)
            .frame(maxWidth: 520)
        }
        .onAppear { AppAnalytics.log("onboarding_started") }
        .onChange(of: page) { _ in Haptics.tick() }
    }

    private func finish() {
        AppAnalytics.log("onboarding_finished", ["page": page])
        model.onboarded = true
        if model.current == nil { model.showDevices = true }
    }
}

enum PageArt { case hero, wifi, allow, dpad, touchpad, typing, tips }

private struct PageView: View {
    let art: PageArt
    let title: LocalizedStringKey
    let text: LocalizedStringKey
    let active: Bool

    var body: some View {
        GeometryReader { geo in
            let small = geo.size.height < 520
            VStack(spacing: small ? 16 : 24) {
                Spacer(minLength: 6)
                TimelineView(.animation(minimumInterval: 1 / 60, paused: !active || Motion.reduced)) { context in
                    let t = Motion.reduced ? 0 : Clock.t(context.date)
                    ZStack {
                        ForEach(0..<3) { i in
                            Circle()
                                .stroke(i % 2 == 0 ? Neon.cyan.opacity(0.22) : Neon.magenta.opacity(0.22), lineWidth: 1)
                                .frame(width: CGFloat(170 + i * 56), height: CGFloat(170 + i * 56))
                                .scaleEffect(1 + 0.03 * sin(t * 1.2 + Double(i)))
                        }
                        artView(t: t)
                    }
                    .offset(y: art == .touchpad ? 0 : 6 * sin(t * 1.4))
                }
                .frame(height: small ? 230 : 290)
                .scaleEffect(active ? 1 : 0.85)
                .opacity(active ? 1 : 0.3)
                .animation(.spring(response: 0.6, dampingFraction: 0.75), value: active)

                VStack(spacing: 12) {
                    Text(title)
                        .font(.system(size: small ? 25 : 30, weight: .bold, design: .rounded))
                        .foregroundStyle(Neon.ink)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                    Text(text)
                        .font(.system(size: small ? 15 : 17))
                        .foregroundStyle(Neon.muted)
                        .multilineTextAlignment(.center)
                        .lineLimit(7)
                        .minimumScaleFactor(0.8)
                }
                .padding(.horizontal, 28)
                .frame(maxWidth: 520)
                .offset(y: active ? 0 : 24)
                .opacity(active ? 1 : 0)
                .animation(.spring(response: 0.6, dampingFraction: 0.8).delay(0.08), value: active)
                Spacer(minLength: 6)
            }
            .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder private func artView(t: Double) -> some View {
        switch art {
        case .hero: HeroArt(t: t)
        case .wifi: WiFiArt(t: t)
        case .allow: AllowArt(t: t)
        case .dpad: DPadArt(t: t)
        case .touchpad: TryTouchpad()
        case .typing: TypingArt(t: t)
        case .tips: TipsArt(t: t)
        }
    }
}

// MARK: - Illustrations

/// Small TV outline used on several pages.
private struct MiniTV<Screen: View>: View {
    var width: CGFloat = 150
    @ViewBuilder var screen: Screen

    var body: some View {
        VStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Neon.panel)
                .overlay(screen.clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous)).padding(5))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Neon.gradient, lineWidth: 1.5))
                .frame(width: width, height: width * 0.6)
                .shadow(color: Neon.cyan.opacity(0.35), radius: 18)
            Capsule().fill(Neon.line).frame(width: width * 0.35, height: 4)
        }
    }
}

/// Small phone outline.
private struct MiniPhone<Screen: View>: View {
    var height: CGFloat = 120
    @ViewBuilder var screen: Screen

    var body: some View {
        RoundedRectangle(cornerRadius: height * 0.16, style: .continuous)
            .fill(Neon.panel)
            .overlay(screen.padding(6))
            .overlay(RoundedRectangle(cornerRadius: height * 0.16, style: .continuous).stroke(Neon.gradient, lineWidth: 1.5))
            .frame(width: height * 0.5, height: height)
            .shadow(color: Neon.magenta.opacity(0.35), radius: 14)
    }
}

/// Phone sending neon pulses to a TV whose screen glows when they arrive.
private struct HeroArt: View {
    let t: Double

    var body: some View {
        let p = (t / 1.4).truncatingRemainder(dividingBy: 1)
        HStack(spacing: 26) {
            MiniPhone(height: 110) {
                Image(systemName: "av.remote")
                    .font(.system(size: 24))
                    .foregroundStyle(Neon.gradient)
            }
            .rotationEffect(.degrees(-8))
            ZStack {
                ForEach(0..<3) { i in
                    let q = (p + Double(i) / 3).truncatingRemainder(dividingBy: 1)
                    Circle()
                        .fill(Neon.cyan)
                        .frame(width: 7, height: 7)
                        .shadow(color: Neon.cyan, radius: 6)
                        .offset(x: CGFloat(-40 + 80 * q))
                        .opacity(sin(q * .pi))
                }
            }
            .frame(width: 30)
            MiniTV(width: 130) {
                LinearGradient(colors: [Neon.cyan.opacity(0.5 + 0.3 * sin(t * 2)), Neon.magenta.opacity(0.5)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                    .overlay(Image(systemName: "play.fill").font(.system(size: 22)).foregroundStyle(.white))
            }
        }
    }
}

/// Wi-Fi arcs that light up one after another between the phone and the TV.
private struct WiFiArt: View {
    let t: Double

    var body: some View {
        VStack(spacing: 18) {
            ZStack {
                ForEach(0..<3) { i in
                    let on = Int(t * 2.5) % 4 > i
                    Circle()
                        .trim(from: 0.62, to: 0.88)
                        .stroke(on ? Neon.cyan : Neon.line, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .frame(width: CGFloat(40 + i * 34), height: CGFloat(40 + i * 34))
                        .shadow(color: on ? Neon.cyan : .clear, radius: 8)
                }
                Circle().fill(Neon.magenta).frame(width: 12, height: 12).offset(y: 2)
                    .shadow(color: Neon.magenta, radius: 6)
            }
            .frame(height: 70)
            HStack(spacing: 70) {
                MiniPhone(height: 84) { Image(systemName: "checkmark").foregroundStyle(Neon.ok) }
                MiniTV(width: 110) {
                    Neon.base.overlay(Image(systemName: "checkmark").foregroundStyle(Neon.ok))
                }
            }
        }
    }
}

/// The TV's own "Allow?" prompt, with the Allow button being pressed.
private struct AllowArt: View {
    let t: Double

    var body: some View {
        let pressed = (t.truncatingRemainder(dividingBy: 2.4)) > 1.6
        MiniTV(width: 230) {
            ZStack {
                Neon.base
                VStack(spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: "iphone").font(.system(size: 12))
                        Text(verbatim: "TV Remote").font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(Neon.ink)
                    HStack(spacing: 8) {
                        Text("Allow")
                            .font(.system(size: 11, weight: .bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .foregroundStyle(pressed ? Neon.base : Neon.ink)
                            .frame(width: 70, height: 24)
                            .background(Capsule().fill(pressed ? Neon.ok : Neon.cyan.opacity(0.35)))
                            .overlay(Capsule().stroke(Neon.cyan, lineWidth: 1.5))
                            .scaleEffect(pressed ? 0.92 : 1 + 0.04 * sin(t * 6))
                            .shadow(color: Neon.cyan.opacity(0.7), radius: 8)
                        Text("Deny")
                            .font(.system(size: 11, weight: .medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .foregroundStyle(Neon.muted)
                            .frame(width: 70, height: 24)
                            .background(Capsule().fill(Neon.glass))
                    }
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 10).fill(Neon.panel))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Neon.line))
            }
        }
        .overlay(alignment: .bottomTrailing) {
            Image(systemName: "hand.point.up.left.fill")
                .font(.system(size: 30))
                .foregroundStyle(Neon.ink)
                .shadow(color: .black.opacity(0.5), radius: 4)
                .offset(x: pressed ? -86 : -70, y: pressed ? -38 : -20)
                .animation(.spring(response: 0.3, dampingFraction: 0.6), value: pressed)
        }
    }
}

/// A D-pad whose arrows light up one by one, then OK.
private struct DPadArt: View {
    let t: Double

    var body: some View {
        let step = Int(t * 1.8) % 6
        ZStack {
            Circle()
                .fill(Neon.panel)
                .overlay(Circle().stroke(Neon.gradient.opacity(0.7), lineWidth: 1.5))
                .frame(width: 170, height: 170)
                .shadow(color: Neon.cyan.opacity(0.3), radius: 20)
            arrow("chevron.up", on: step == 0).offset(y: -56)
            arrow("chevron.right", on: step == 1).offset(x: 56)
            arrow("chevron.down", on: step == 2).offset(y: 56)
            arrow("chevron.left", on: step == 3).offset(x: -56)
            Text(verbatim: "OK")
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundStyle(Neon.ink)
                .frame(width: 60, height: 60)
                .background(Circle().fill(step >= 4 ? Neon.cyan.opacity(0.45) : Neon.cyan.opacity(0.15)))
                .overlay(Circle().stroke(Neon.cyan, lineWidth: 1.5))
                .scaleEffect(step == 4 ? 0.9 : 1)
                .shadow(color: Neon.cyan.opacity(step >= 4 ? 0.8 : 0.3), radius: 12)
                .animation(.spring(response: 0.25, dampingFraction: 0.55), value: step)
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private func arrow(_ name: String, on: Bool) -> some View {
        Image(systemName: name)
            .font(.system(size: 22, weight: .bold))
            .foregroundStyle(on ? Neon.cyan : Neon.muted)
            .shadow(color: on ? Neon.cyan : .clear, radius: 8)
            .scaleEffect(on ? 1.25 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.55), value: on)
    }
}

/// A real little touchpad: swipes light up the arrow they would send.
private struct TryTouchpad: View {
    @State private var origin: CGPoint?
    @State private var shown: String?
    @State private var tapped = false
    @State private var count = 0

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(Neon.panel)
                .overlay(SpinningBorder(shape: RoundedRectangle(cornerRadius: 26, style: .continuous), lineWidth: 1.5))
            if let shown {
                Image(systemName: shown)
                    .font(.system(size: 46, weight: .bold))
                    .foregroundStyle(Neon.gradient)
                    .shadow(color: Neon.cyan, radius: 12)
                    .transition(.scale.combined(with: .opacity))
                    .id("\(shown)\(count)")
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "hand.draw")
                        .font(.system(size: 34, weight: .light))
                        .foregroundStyle(Neon.gradient)
                    Text("Try it here")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Neon.muted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            Circle()
                .stroke(Neon.cyan, lineWidth: 2)
                .frame(width: 60, height: 60)
                .scaleEffect(tapped ? 2.2 : 0.5)
                .opacity(tapped ? 0 : 0.9)
                .allowsHitTesting(false)
        }
        .frame(width: 230, height: 200)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    if origin == nil { origin = value.location }
                    guard let start = origin else { return }
                    let dx = value.location.x - start.x, dy = value.location.y - start.y
                    guard max(abs(dx), abs(dy)) > 36 else { return }
                    let icon = abs(dx) > abs(dy) ? (dx > 0 ? "chevron.right" : "chevron.left")
                                                 : (dy > 0 ? "chevron.down" : "chevron.up")
                    Haptics.tick()
                    count += 1
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.6)) { shown = icon }
                    origin = value.location
                }
                .onEnded { value in
                    if hypot(value.translation.width, value.translation.height) < 10 {
                        Haptics.tap()
                        count += 1
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.6)) { shown = "checkmark.circle.fill" }
                        tapped = false
                        withAnimation(.easeOut(duration: 0.5)) { tapped = true }
                    }
                    origin = nil
                }
        )
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityLabel(Text("Touchpad"))
    }
}

/// Letters typed on the phone appear in the TV's search field.
private struct TypingArt: View {
    let t: Double
    private let word = Array("Neon")

    var body: some View {
        let count = Int(t * 3.2) % (word.count + 5)
        let shown = String(word.prefix(min(count, word.count)))
        HStack(spacing: 30) {
            MiniPhone(height: 120) {
                VStack(spacing: 4) {
                    Spacer()
                    RoundedRectangle(cornerRadius: 4).stroke(Neon.cyan.opacity(0.6))
                        .frame(height: 14)
                        .overlay(Text(verbatim: shown).font(.system(size: 8, weight: .semibold)).foregroundStyle(Neon.ink))
                    ForEach(0..<3) { _ in
                        HStack(spacing: 2) {
                            ForEach(0..<5) { _ in RoundedRectangle(cornerRadius: 1.5).fill(Neon.line).frame(height: 7) }
                        }
                    }
                }
            }
            MiniTV(width: 150) {
                ZStack(alignment: .top) {
                    Neon.base
                    HStack(spacing: 4) {
                        Image(systemName: "magnifyingglass").font(.system(size: 10))
                        Text(verbatim: shown).font(.system(size: 12, weight: .semibold))
                        Rectangle().fill(Neon.cyan).frame(width: 1.5, height: 12)
                            .opacity(Int(t * 3) % 2 == 0 ? 1 : 0.2)
                        Spacer()
                    }
                    .foregroundStyle(Neon.ink)
                    .padding(.horizontal, 8)
                    .frame(height: 22)
                    .background(RoundedRectangle(cornerRadius: 6).stroke(Neon.cyan.opacity(0.7)))
                    .padding(8)
                }
            }
        }
    }
}

/// Four small extras orbiting the gear.
private struct TipsArt: View {
    let t: Double
    private let icons = ["pin.fill", "pencil", "iphone.radiowaves.left.and.right", "paintpalette.fill"]

    var body: some View {
        ZStack {
            Image(systemName: "gearshape.fill")
                .font(.system(size: 54))
                .foregroundStyle(Neon.gradient)
                .rotationEffect(.degrees(t * 20))
                .shadow(color: Neon.cyan.opacity(0.5), radius: 14)
            ForEach(icons.indices, id: \.self) { i in
                let a = t * 0.6 + Double(i) * .pi / 2
                Image(systemName: icons[i])
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(i % 2 == 0 ? Neon.cyan : Neon.magenta)
                    .frame(width: 46, height: 46)
                    .background(Circle().fill(Neon.panel))
                    .overlay(Circle().stroke(Neon.line))
                    .offset(x: 92 * cos(a), y: 92 * sin(a))
            }
        }
    }
}
