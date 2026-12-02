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
    @State private var tab: RemoteTab = {
        if let scene = ScreenshotMode.scene, let tab = RemoteTab(rawValue: scene) { return tab }
        return RemoteTab(rawValue: UserDefaults.standard.string(forKey: "startTab") ?? "") ?? .remote
    }()

    var body: some View {
        content
            .id(accent) // rebuild with the new neon colour
            .overlay { ConnectionOverlay() }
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

    private var content: some View {
        VStack(spacing: 0) {
            HeaderView()
                .padding(.horizontal, 18)
                .padding(.top, 6)

            ZStack {
                switch tab {
                case .remote: RemoteTabView().transition(.opacity)
                case .touchpad: TouchpadTabView().transition(.opacity)
                case .apps: AppsTabView().transition(.opacity)
                case .more: MoreTabView().transition(.opacity)
                }
            }
            .frame(maxWidth: 520, maxHeight: .infinity)
            .animation(.easeInOut(duration: 0.2), value: tab)

            TabBar(tab: $tab)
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
                        Text(statusText)
                            .font(.system(size: 12))
                            .foregroundStyle(Neon.muted)
                    }
                    Image(systemName: "chevron.down")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Neon.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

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
            default:
                EmptyView()
            }
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.8), value: model.connection)
    }

    private func card(icon: String, tint: Color, title: LocalizedStringKey, text: LocalizedStringKey,
                      actionTitle: LocalizedStringKey?, action: (() -> Void)?) -> some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 16) {
                ApprovalIcon(icon: icon, tint: tint)
                Text(title)
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(Neon.ink)
                    .multilineTextAlignment(.center)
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
                Button { model.disconnect(); model.showDevices = true } label: {
                    Text("Choose another TV")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Neon.cyan)
                        .frame(minHeight: 44)
                }
            }
            .padding(24)
            .background(GlassSurface(pressed: false, cornerRadius: 28))
            .padding(24)
            .frame(maxWidth: 460)
        }
        .transition(.opacity.combined(with: .scale(scale: 0.94)))
    }
}

private struct ApprovalIcon: View {
    let icon: String
    let tint: Color
    @State private var ring = false

    var body: some View {
        ZStack {
            Circle()
                .stroke(tint.opacity(0.5), lineWidth: 2)
                .frame(width: 86, height: 86)
                .scaleEffect(ring ? 1.35 : 0.9)
                .opacity(ring ? 0 : 1)
            Circle()
                .fill(tint.opacity(0.12))
                .frame(width: 86, height: 86)
            Image(systemName: icon)
                .font(.system(size: 36, weight: .medium))
                .foregroundStyle(tint)
                .shadow(color: tint.opacity(0.6), radius: 10)
        }
        .onAppear {
            guard !Motion.reduced else { return }
            withAnimation(.easeOut(duration: 1.6).repeatForever(autoreverses: false)) { ring = true }
        }
    }
}
