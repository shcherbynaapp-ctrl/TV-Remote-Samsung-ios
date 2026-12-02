import SwiftUI

/// Finds TVs on the Wi-Fi, lists saved ones, and lets the person type an address.
struct DevicesView: View {
    @EnvironmentObject var model: AppModel
    @StateObject private var discovery = TVDiscovery()
    @State private var manualAddress = ""
    @State private var showManual = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            NeonBackground()
            ScrollView {
                VStack(spacing: 20) {
                    header
                    Radar(active: discovery.isScanning)
                        .frame(height: 150)

                    if !discovery.hasWiFi {
                        hint(icon: "wifi.slash", text: "Connect your iPhone to the same Wi-Fi as your TV, then search again.")
                    }

                    if !model.savedTVs.isEmpty {
                        section("Saved TVs") {
                            ForEach(model.savedTVs) { tv in
                                row(name: tv.name, detail: tv.model.isEmpty ? tv.host : "\(tv.model) · \(tv.host)",
                                    selected: tv.host == model.current?.host) { model.select(tv) }
                                .contextMenu {
                                    Button(role: .destructive) { model.forget(tv) } label: {
                                        Label("Forget this TV", systemImage: "trash")
                                    }
                                }
                            }
                        }
                    }

                    let fresh = discovery.found.filter { tv in !model.savedTVs.contains { $0.host == tv.host } }
                    section("Found on your network") {
                        if fresh.isEmpty {
                            Text(discovery.isScanning ? LocalizedStringKey("Searching…") : LocalizedStringKey("No new TVs found."))
                                .font(.system(size: 14))
                                .foregroundStyle(Neon.muted)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, 6)
                        }
                        ForEach(fresh) { tv in
                            row(name: tv.name, detail: tv.model.isEmpty ? tv.host : "\(tv.model) · \(tv.host)", selected: false) {
                                model.select(SavedTV(name: tv.name, host: tv.host, model: tv.model))
                            }
                            .transition(.move(edge: .top).combined(with: .opacity))
                        }
                    }
                    .animation(.spring(), value: fresh)

                    manual

                    hint(icon: "info.circle",
                         text: "Works with Samsung Smart TVs with Tizen (2016 and newer). The TV must be on and connected to the same Wi-Fi.")
                }
                .padding(20)
            }
            .scrollIndicators(.hidden)
        }
        .onAppear {
            if ScreenshotMode.isOn { return }
            discovery.start()
            AppAnalytics.log("tv_search_started")
        }
        .onDisappear { discovery.stop() }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Your TVs")
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundStyle(Neon.ink)
                Text("Pick a TV to connect")
                    .font(.system(size: 15))
                    .foregroundStyle(Neon.muted)
            }
            Spacer()
            Button { discovery.start() } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 17, weight: .semibold))
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(GlassKeyStyle(cornerRadius: 22, height: 44))
            .frame(width: 44)
            .disabled(discovery.isScanning)
            .accessibilityLabel(Text("Search again"))
            if model.current != nil {
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 15, weight: .bold))
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(GlassKeyStyle(cornerRadius: 22, height: 44))
                .frame(width: 44)
                .accessibilityLabel(Text("Close"))
            }
        }
    }

    private var manual: some View {
        VStack(spacing: 10) {
            Button {
                withAnimation(.spring()) { showManual.toggle() }
            } label: {
                HStack {
                    Image(systemName: "keyboard")
                    Text("Enter the TV’s IP address")
                    Spacer()
                    Image(systemName: showManual ? "chevron.up" : "chevron.down")
                }
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Neon.cyan)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if showManual {
                HStack(spacing: 10) {
                    TextField(text: $manualAddress, prompt: Text(verbatim: "192.168.1.20").foregroundStyle(Neon.muted)) {
                        Text("IP address")
                    }
                    .keyboardType(.decimalPad)
                    .foregroundStyle(Neon.ink)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 48)
                    .background(GlassSurface(pressed: false, cornerRadius: 16))

                    Button(action: connectManual) { Text("Connect") }
                        .buttonStyle(GlassKeyStyle(height: 48))
                        .frame(width: 110)
                        .disabled(!TVDiscovery.isValidAddress(manualAddress))
                }
                Text("On the TV: Settings › General › Network › Network Status › IP Settings.")
                    .font(.system(size: 12))
                    .foregroundStyle(Neon.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(14)
        .background(GlassSurface(pressed: false, cornerRadius: 22))
    }

    private func connectManual() {
        let host = manualAddress.trimmingCharacters(in: .whitespaces)
        Task {
            let found = await TVDiscovery.probe(host, timeout: 3)
            model.select(SavedTV(name: found?.name ?? "Samsung TV", host: host, model: found?.model ?? ""))
        }
    }

    private func section<Content: View>(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 10) {
            SectionLabel(text: title)
            content()
        }
    }

    private func row(name: String, detail: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: "tv")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(selected ? Neon.cyan : Neon.ink)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Neon.cyan.opacity(selected ? 0.15 : 0.06)))
                VStack(alignment: .leading, spacing: 2) {
                    Text(name)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Neon.ink)
                        .lineLimit(1)
                    Text(detail)
                        .font(.system(size: 12))
                        .foregroundStyle(Neon.muted)
                        .lineLimit(1)
                }
                Spacer()
                Image(systemName: selected ? "checkmark.circle.fill" : "chevron.right")
                    .foregroundStyle(selected ? Neon.cyan : Neon.muted)
            }
            .padding(12)
            .background(GlassSurface(pressed: selected, cornerRadius: 20))
            .contentShape(Rectangle())
        }
        .buttonStyle(SqueezeStyle())
    }

    private func hint(icon: String, text: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon).foregroundStyle(Neon.cyan)
            Text(text)
                .font(.system(size: 13))
                .foregroundStyle(Neon.muted)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }
}

/// Sweeping radar while the search runs.
private struct Radar: View {
    let active: Bool
    @State private var angle: Double = 0
    @State private var wave = false

    var body: some View {
        ZStack {
            ForEach(0..<3) { i in
                Circle()
                    .stroke(Neon.cyan.opacity(0.15 + Double(i) * 0.05), lineWidth: 1)
                    .frame(width: CGFloat(60 + i * 45), height: CGFloat(60 + i * 45))
            }
            if active {
                Circle()
                    .fill(AngularGradient(colors: [Neon.cyan.opacity(0), Neon.cyan.opacity(0.45)],
                                          center: .center, startAngle: .degrees(0), endAngle: .degrees(90)))
                    .frame(width: 150, height: 150)
                    .rotationEffect(.degrees(angle))
                    .mask(Circle().frame(width: 150, height: 150))
                Circle()
                    .stroke(Neon.magenta.opacity(0.6), lineWidth: 1.5)
                    .frame(width: 60, height: 60)
                    .scaleEffect(wave ? 2.5 : 1)
                    .opacity(wave ? 0 : 0.8)
            }
            Image(systemName: "tv")
                .font(.system(size: 26, weight: .medium))
                .foregroundStyle(Neon.gradient)
                .shadow(color: Neon.cyan.opacity(0.6), radius: 10)
        }
        .onAppear(perform: animate)
        .onChange(of: active) { _ in animate() }
        .accessibilityHidden(true)
    }

    private func animate() {
        guard active, !Motion.reduced else { return }
        angle = 0
        wave = false
        withAnimation(.linear(duration: 2.4).repeatForever(autoreverses: false)) { angle = 360 }
        withAnimation(.easeOut(duration: 1.8).repeatForever(autoreverses: false)) { wave = true }
    }
}
