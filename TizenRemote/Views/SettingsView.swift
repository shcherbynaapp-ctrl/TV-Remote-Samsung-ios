import SwiftUI
import StoreKit

struct SettingsView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @AppStorage("hapticStrength") private var hapticStrength = 1
    @AppStorage("reduceMotion") private var reduceMotion = false
    @AppStorage("accent") private var accent = Accent.cyan.rawValue
    @AppStorage("keepAwake") private var keepAwake = true
    @AppStorage("phoneVolume") private var phoneVolume = true
    @AppStorage("startTab") private var startTab = RemoteTab.remote.rawValue
    @AppStorage("autoKeyboard") private var autoKeyboard = true
    @AppStorage("shakeToMute") private var shakeToMute = false
    @State private var openHelp: Int?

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
                        Toggle(isOn: $autoKeyboard) {
                            caption("Keyboard opens by itself", "When a search field opens on the TV, the iPhone keyboard appears")
                        }
                        .tint(Neon.cyan)
                        Toggle(isOn: $shakeToMute) {
                            caption("Shake to mute", "Shake the iPhone to mute or unmute the TV")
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

                    group("Help") {
                        help(0, "The app doesn’t find my TV",
                             "Turn the TV on and make sure the iPhone and the TV use the same Wi-Fi (not a guest network). Check that Local Network is on for TV Remote in iPhone Settings › Privacy & Security › Local Network. You can also enter the TV’s IP address by hand: on the TV open Settings › General › Network › Network Status.")
                        help(1, "The TV doesn’t ask to allow the phone",
                             "On the TV open Settings › General › External Device Manager › Device Connection Manager. Set Access Notification to “First Time Only” and make sure TV Remote is not in the blocked list, then reconnect.")
                        help(2, "Typing doesn’t reach the TV",
                             "Text can only go into a text field that is open on the TV. Open the search in YouTube or another app first: the iPhone keyboard then appears by itself. Some apps use their own keyboard that doesn’t accept typing from a phone.")
                        help(3, "The TV doesn’t turn on",
                             "A Samsung TV can be turned off from the app, but most models switch off Wi-Fi in standby, so the first switch-on needs the TV’s own remote.")
                    }

                    group("About") {
                        linkRow("Replay the tutorial", icon: "sparkles") {
                            dismiss()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                                withAnimation { model.onboarded = false }
                            }
                        }
                        linkRow("Rate the app", icon: "star") {
                            // Open the review page itself: iOS often hides the
                            // system rating sheet, so a button can't rely on it.
                            AppAnalytics.log("review_settings")
                            ReviewPolicy.rateTapped()
                            openURL(Links.writeReview)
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

    /// A question that opens to show its answer.
    private func help(_ id: Int, _ question: LocalizedStringKey, _ answer: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { openHelp = openHelp == id ? nil : id }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "questionmark.bubble")
                        .foregroundStyle(Neon.cyan)
                        .frame(width: 24)
                    Text(question)
                        .foregroundStyle(Neon.ink)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Neon.muted)
                        .rotationEffect(.degrees(openHelp == id ? 180 : 0))
                }
                .frame(minHeight: 36)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if openHelp == id {
                Text(answer)
                    .font(.system(size: 14))
                    .foregroundStyle(Neon.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, 36)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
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
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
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
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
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
