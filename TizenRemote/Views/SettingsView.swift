import SwiftUI
import StoreKit

struct SettingsView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.requestReview) private var requestReview
    @AppStorage("hapticStrength") private var hapticStrength = 1
    @AppStorage("reduceMotion") private var reduceMotion = false
    @AppStorage("accent") private var accent = Accent.cyan.rawValue
    @AppStorage("keepAwake") private var keepAwake = true
    @AppStorage("phoneVolume") private var phoneVolume = true
    @AppStorage("startTab") private var startTab = RemoteTab.remote.rawValue

    var body: some View {
        ZStack {
            NeonBackground()
            ScrollView {
                VStack(spacing: 20) {
                    HStack {
                        Text("Settings")
                            .font(.system(size: 30, weight: .bold, design: .rounded))
                            .foregroundStyle(Neon.ink)
                        Spacer()
                        Button { dismiss() } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 15, weight: .bold))
                                .frame(width: 44, height: 44)
                        }
                        .buttonStyle(GlassKeyStyle(cornerRadius: 22, height: 44))
                        .frame(width: 44)
                        .accessibilityLabel(Text("Close"))
                    }

                    group("Appearance") {
                        AccentPicker(selection: $accent)
                        Toggle(isOn: $reduceMotion) {
                            caption("Reduce motion", "Calmer background and fewer animations, saves battery")
                        }
                        .tint(Neon.cyan)
                    }

                    group("Controls") {
                        Toggle(isOn: $phoneVolume) {
                            caption("iPhone volume buttons", "The side buttons change the TV volume while the remote is open")
                        }
                        .tint(Neon.cyan)
                        Toggle(isOn: $keepAwake) {
                            caption("Keep screen on", "The iPhone screen stays on while the remote is open")
                        }
                        .tint(Neon.cyan)
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Start tab")
                            Picker(selection: $startTab) {
                                ForEach(RemoteTab.allCases) { tab in Text(tab.title).tag(tab.rawValue) }
                            } label: { Text("Start tab") }
                            .pickerStyle(.segmented)
                        }
                        Toggle(isOn: $model.hapticsOn) { Text("Haptics") }
                            .tint(Neon.cyan)
                        if model.hapticsOn {
                            Picker(selection: $hapticStrength) {
                                Text("Soft").tag(0)
                                Text("Medium").tag(1)
                                Text("Strong").tag(2)
                            } label: { Text("Strength") }
                            .pickerStyle(.segmented)
                            .onChange(of: hapticStrength) { _ in Haptics.tap() }
                        }
                    }

                    group("Touchpad") {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Sensitivity")
                            Slider(value: $model.sensitivity, in: 0...1)
                                .tint(Neon.cyan)
                        }
                    }

                    group("TV") {
                        linkRow("Change TV", icon: "tv") {
                            dismiss()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { model.showDevices = true }
                        }
                        linkRow("Reconnect", icon: "arrow.triangle.2.circlepath") { model.connect() }
                    }

                    group("About") {
                        linkRow("Replay the tutorial", icon: "sparkles") {
                            dismiss()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                                withAnimation { model.onboarded = false }
                            }
                        }
                        linkRow("Rate the app", icon: "star") {
                            ReviewPolicy.finish()
                            requestReview()
                        }
                        linkRow("Help & support", icon: "questionmark.circle") { openURL(Links.support) }
                        linkRow("Privacy policy", icon: "hand.raised") { openURL(Links.privacy) }
                    }

                    Text("TV Remote is an independent app and is not affiliated with Samsung Electronics. Samsung and Tizen are trademarks of their owners.")
                        .font(.system(size: 12))
                        .foregroundStyle(Neon.muted)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(verbatim: "v\(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0") (\(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"))")
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(Neon.muted.opacity(0.7))
                }
                .padding(20)
                .foregroundStyle(Neon.ink)
            }
            .scrollIndicators(.hidden)
        }
        .id(accent)
    }

    private func caption(_ title: LocalizedStringKey, _ detail: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            Text(detail)
                .font(.system(size: 12))
                .foregroundStyle(Neon.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func group<Content: View>(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 10) {
            SectionLabel(text: title)
            VStack(spacing: 14) { content() }
                .padding(16)
                .background(GlassSurface(pressed: false, cornerRadius: 22))
        }
    }

    private func linkRow(_ title: LocalizedStringKey, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .foregroundStyle(Neon.cyan)
                    .frame(width: 24)
                Text(title)
                    .foregroundStyle(Neon.ink)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Neon.muted)
            }
            .frame(minHeight: 36)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Four neon swatches.
private struct AccentPicker: View {
    @Binding var selection: String

    var body: some View {
        HStack(spacing: 10) {
            ForEach(Accent.allCases) { accent in
                let selected = selection == accent.rawValue
                Button {
                    Haptics.tick()
                    withAnimation(.easeInOut(duration: 0.3)) { selection = accent.rawValue }
                } label: {
                    VStack(spacing: 6) {
                        Circle()
                            .fill(RadialGradient(colors: [accent.color, accent.color.opacity(0.45)],
                                                 center: .topLeading, startRadius: 0, endRadius: 34))
                            .frame(width: 38, height: 38)
                            .overlay(Circle().stroke(Color.white.opacity(selected ? 0.9 : 0), lineWidth: 2))
                            .shadow(color: accent.color.opacity(selected ? 0.9 : 0.3), radius: selected ? 12 : 4)
                            .scaleEffect(selected ? 1.08 : 1)
                        Text(accent.title)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(selected ? Neon.ink : Neon.muted)
                    }
                    .frame(maxWidth: .infinity, minHeight: 60)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }
}
