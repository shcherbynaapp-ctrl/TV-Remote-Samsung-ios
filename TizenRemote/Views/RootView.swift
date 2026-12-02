import SwiftUI

enum RemoteTab: String, CaseIterable, Identifiable {
    case remote, touchpad, apps, more
    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .remote: return "Remote"
        case .touchpad: return "Touchpad"
        case .apps: return "Apps"
        case .more: return "More"
        }
    }

    var icon: String {
        switch self {
        case .remote: return "av.remote"
        case .touchpad: return "hand.draw"
        case .apps: return "square.grid.2x2"
        case .more: return "circle.grid.3x3"
        }
    }
}

struct RootView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        ZStack {
            NeonBackground()
            if model.onboarded {
                MainView()
                    .transition(.opacity.combined(with: .scale(scale: 1.04)))
            } else {
                OnboardingView()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.45), value: model.onboarded)
    }
}

struct MainView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("accent") private var accent = Accent.cyan.rawValue
    @AppStorage("keepAwake") private var keepAwake = true
    @AppStorage("phoneVolume") private var phoneVolume = true
    @State private var previousTab: RemoteTab = .remote
    @State private var tab: RemoteTab = {
        if let scene = ScreenshotMode.scene, let tab = RemoteTab(rawValue: scene) { return tab }
        return RemoteTab(rawValue: UserDefaults.standard.string(forKey: "startTab") ?? "") ?? .remote
    }()

    var body: some View {
        content
            .id(accent) // rebuild with the new neon colour
            .overlay { ConnectionOverlay() }
            .overlay(alignment: .top) { ToastView() }
            .overlay { NeonBurst(trigger: model.celebrate) }
            .overlay {
                if model.showReview {
                    ReviewPromptView()
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .sheet(isPresented: $model.showDevices) {
                DevicesView()
                    .environmentObject(model)
                    .presentationDetents([.large])
                    .presentationBackground(Neon.base)
            }
            .sheet(isPresented: $model.showKeyboard) {
                KeyboardSheet()
                    .environmentObject(model)
                    .presentationDetents([.height(330), .large])
                    .presentationDragIndicator(.visible)
                    .presentationBackground(Neon.base)
            }
            .onReceive(NotificationCenter.default.publisher(for: .deviceDidShake)) { _ in model.shook() }
            .sheet(isPresented: $model.showSettings) {
                SettingsView()
                    .environmentObject(model)
                    .presentationBackground(Neon.base)
            }
            .background(PhoneVolumeHost().frame(width: 1, height: 1))
            .onAppear {
                if model.current == nil { model.showDevices = true } else { model.reconnectIfNeeded() }
                UIApplication.shared.isIdleTimerDisabled = keepAwake
                PhoneVolumeButtons.shared.onUp = { model.press(.volumeUp) }
                PhoneVolumeButtons.shared.onDown = { model.press(.volumeDown) }
                updatePhoneVolume()
            }
            .onDisappear {
                UIApplication.shared.isIdleTimerDisabled = false
                PhoneVolumeButtons.shared.stop()
            }
            .onChange(of: keepAwake) { UIApplication.shared.isIdleTimerDisabled = $0 }
            .onChange(of: phoneVolume) { _ in updatePhoneVolume() }
            .onChange(of: model.connection) { _ in updatePhoneVolume() }
            .onChange(of: scenePhase) { _ in updatePhoneVolume() }
    }

    /// Side buttons drive the TV only while connected and the app is in front.
    private func updatePhoneVolume() {
        if phoneVolume && model.isConnected && scenePhase == .active && !ScreenshotMode.isOn {
            PhoneVolumeButtons.shared.start()
        } else {
            PhoneVolumeButtons.shared.stop()
        }
    }

    /// New tab slides in from the side it is on in the tab bar.
    private var slide: AnyTransition {
        let forward = (RemoteTab.allCases.firstIndex(of: tab) ?? 0) >= (RemoteTab.allCases.firstIndex(of: previousTab) ?? 0)
        return .asymmetric(
            insertion: .offset(x: forward ? 60 : -60).combined(with: .opacity),
            removal: .offset(x: forward ? -60 : 60).combined(with: .opacity))
    }

    private var content: some View {
        VStack(spacing: 0) {
            HeaderView()
                .padding(.horizontal, 18)
                .padding(.top, 6)

            ZStack {
                switch tab {
                case .remote: RemoteTabView().transition(slide)
                case .touchpad: TouchpadTabView().transition(slide)
                case .apps: AppsTabView().transition(slide)
                case .more: MoreTabView().transition(slide)
                }
            }
            .frame(maxWidth: 520, maxHeight: .infinity)
            .clipped()
            .animation(.spring(response: 0.42, dampingFraction: 0.86), value: tab)

            TabBar(tab: Binding(get: { tab }, set: { new in previousTab = tab; tab = new }))
                .padding(.horizontal, 18)
                .padding(.bottom, 4)
        }
    }
}

/// TV name, connection dot, and buttons for the TV list and Settings.
struct HeaderView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        HStack(spacing: 12) {
            Button { model.showDevices = true } label: {
                HStack(spacing: 10) {
                    PulseDot(color: dotColor)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(model.current?.name ?? String(localized: "Choose a TV"))
                            .font(.system(size: 17, weight: .semibold, design: .rounded))
                            .foregroundStyle(Neon.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                        Text(statusText)
                            .font(.system(size: 12))
                            .foregroundStyle(model.connection == .connected ? Neon.ok : Neon.muted)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .contentTransition(.opacity)
                            .animation(.easeInOut, value: model.connection)
                    }
                    Image(systemName: "chevron.down")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Neon.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button { model.showKeyboard = true } label: {
                Image(systemName: "keyboard")
                    .font(.system(size: 17, weight: .medium))
                    .frame(width: 44, height: 44)
                    .overlay(alignment: .topTrailing) {
                        if model.keyboardOpenOnTV {
                            Circle().fill(Neon.ok).frame(width: 9, height: 9)
                                .shadow(color: Neon.ok, radius: 4)
                                .offset(x: -8, y: 8)
                                .transition(.scale)
                        }
                    }
            }
            .buttonStyle(GlassKeyStyle(cornerRadius: 22, height: 44))
            .frame(width: 44)
            .accessibilityLabel(Text("Keyboard"))

            Button { model.showSettings = true } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 18, weight: .medium))
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(GlassKeyStyle(cornerRadius: 22, height: 44))
            .frame(width: 44)
            .accessibilityLabel(Text("Settings"))
        }
    }

    private var dotColor: Color {
        switch model.connection {
        case .connected: return Neon.ok
        case .connecting, .waitingForApproval: return Neon.cyan
        case .denied, .failed: return Neon.danger
        case .idle: return Neon.muted
        }
    }

    private var statusText: LocalizedStringKey {
        switch model.connection {
        case .connected: return "Connected"
        case .connecting: return "Connecting…"
        case .waitingForApproval: return "Waiting for approval on TV"
        case .denied: return "Access denied on TV"
        case .failed: return "Not connected"
        case .idle: return "Tap to choose a TV"
        }
    }
}

struct TabBar: View {
    @Binding var tab: RemoteTab
    @Namespace private var glow

    var body: some View {
        HStack(spacing: 4) {
            ForEach(RemoteTab.allCases) { item in
                Button {
                    Haptics.tick()
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) { tab = item }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: item.icon)
                            .font(.system(size: 19, weight: .medium))
                        Text(item.title)
                            .font(.system(size: 11, weight: .medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(tab == item ? Neon.cyan : Neon.muted)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background {
                        if tab == item {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(Neon.cyan.opacity(0.1))
                                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Neon.cyan.opacity(0.35)))
                                .matchedGeometryEffect(id: "tab", in: glow)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(5)
        .background(GlassSurface(pressed: false, cornerRadius: 21))
    }
}

/// Full-screen hints while connecting: "Allow on your TV", denied, not reachable.
struct ConnectionOverlay: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        Group {
            switch model.connection {
            case .waitingForApproval:
                card(icon: "tv.badge.wifi", tint: Neon.cyan,
                     title: "Allow on your TV",
                     text: "A request from “TV Remote” is on your TV screen. Select Allow with the TV’s remote. You only need to do this once.",
                     actionTitle: nil, action: nil)
            case .denied:
                card(icon: "hand.raised", tint: Neon.danger,
                     title: "The TV blocked this phone",
                     text: "On the TV open Settings › General › External Device Manager › Device Connection Manager › Device List, allow “TV Remote”, then try again.",
                     actionTitle: "Try again", action: { model.connect() })
            case .failed where model.showFailure:
                card(icon: "wifi.exclamationmark", tint: Neon.danger,
                     title: "Can’t reach the TV",
                     text: "Check that the TV is on (not in standby) and that the iPhone is on the same Wi-Fi. If the TV’s address changed, choose it again from the list.",
                     actionTitle: "Try again", action: { model.connect() },
                     dismiss: { withAnimation(.spring()) { model.showFailure = false } })
            default:
                EmptyView()
            }
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.8), value: model.connection)
        .animation(.spring(response: 0.45, dampingFraction: 0.8), value: model.showFailure)
    }

    private func card(icon: String, tint: Color, title: LocalizedStringKey, text: LocalizedStringKey,
                      actionTitle: LocalizedStringKey?, action: (() -> Void)?,
                      dismiss: (() -> Void)? = nil) -> some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 16) {
                ApprovalIcon(icon: icon, tint: tint)
                Text(title)
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(Neon.ink)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.7)
                Text(text)
                    .font(.system(size: 15))
                    .foregroundStyle(Neon.muted)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if let actionTitle, let action {
                    Button(action: action) { Text(actionTitle) }
                        .buttonStyle(NeonButtonStyle())
                        .padding(.top, 4)
                }
                Button { model.disconnect(); model.showFailure = false; model.showDevices = true } label: {
                    Text("Choose another TV")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Neon.cyan)
                        .frame(minHeight: 44)
                }
            }
            .padding(24)
            .background(GlassSurface(pressed: false, cornerRadius: 28))
            .overlay(SpinningBorder(shape: RoundedRectangle(cornerRadius: 28, style: .continuous), lineWidth: 1.2).opacity(0.7))
            .overlay(alignment: .topTrailing) {
                if let dismiss {
                    Button(action: dismiss) {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(Neon.muted)
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel(Text("Close"))
                }
            }
            .padding(24)
            .frame(maxWidth: 460)
        }
        .transition(.opacity.combined(with: .scale(scale: 0.94)))
    }
}

private struct ApprovalIcon: View {
    let icon: String
    let tint: Color

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: Motion.reduced)) { context in
            let t = Clock.t(context.date)
            ZStack {
                ForEach(0..<2) { i in
                    let phase = Motion.reduced ? 0.5 : ((t + Double(i) * 0.8) / 1.6).truncatingRemainder(dividingBy: 1)
                    Circle()
                        .stroke(tint.opacity(0.6 * (1 - phase)), lineWidth: 2)
                        .frame(width: 86, height: 86)
                        .scaleEffect(0.9 + phase * 0.6)
                }
                Circle()
                    .fill(tint.opacity(0.12))
                    .frame(width: 86, height: 86)
                Image(systemName: icon)
                    .font(.system(size: 36, weight: .medium))
                    .foregroundStyle(tint)
                    .shadow(color: tint.opacity(0.6), radius: 10)
                    .offset(y: Motion.reduced ? 0 : 3 * sin(t * 2.4))
            }
        }
        .frame(width: 130, height: 130)
    }
}

/// Toast at the top: a glass capsule with an icon, slides down and away.
struct ToastView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        Group {
            if let toast = model.toast {
                HStack(spacing: 10) {
                    Image(systemName: toast.icon)
                        .foregroundStyle(Neon.cyan)
                        .symbolEffect(.bounce, value: toast.id)
                    Text(toast.text)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(Neon.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
                .background(Capsule().fill(Neon.panel))
                .overlay(Capsule().stroke(Neon.gradient.opacity(0.7), lineWidth: 1))
                .shadow(color: Neon.cyan.opacity(0.35), radius: 16)
                .padding(.top, 6)
                .padding(.horizontal, 40)
                .transition(.move(edge: .top).combined(with: .opacity).combined(with: .scale(scale: 0.9)))
                .id(toast.id)
                .allowsHitTesting(false)
            }
        }
    }
}

/// A burst of neon sparks from the middle of the screen, for the first
/// successful connection to a TV.
struct NeonBurst: View {
    let trigger: Int
    @State private var start: Date?

    var body: some View {
        TimelineView(.animation(paused: start == nil)) { context in
            Canvas { ctx, size in
                guard let start else { return }
                let t = context.date.timeIntervalSince(start)
                guard t < 1.6 else { return }
                let center = CGPoint(x: size.width / 2, y: size.height * 0.42)
                let colors: [Color] = [Neon.cyan, Neon.magenta, Neon.violet, Neon.ok, .white]
                for i in 0..<64 {
                    let angle = Double(i) / 64 * 2 * .pi + Double(i % 7) * 0.13
                    let speed = 180 + Double((i * 37) % 140)
                    let d = speed * t - 60 * t * t
                    let x = center.x + CGFloat(cos(angle) * d)
                    let y = center.y + CGFloat(sin(angle) * d + 140 * t * t)
                    let fade = max(0, 1 - t / 1.6)
                    let r = CGFloat(2 + (i % 3))
                    ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                             with: .color(colors[i % colors.count].opacity(fade)))
                }
            }
        }
        .allowsHitTesting(false)
        .ignoresSafeArea()
        .onChange(of: trigger) { _ in
            guard !Motion.reduced else { return }
            start = Date()
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.7) { start = nil }
        }
    }
}

extension Notification.Name {
    static let deviceDidShake = Notification.Name("deviceDidShake")
}

/// UIKit reports a shake to the key window; pass it on to SwiftUI.
extension UIWindow {
    open override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
        super.motionEnded(motion, with: event)
        if motion == .motionShake { NotificationCenter.default.post(name: .deviceDidShake, object: nil) }
    }
}
