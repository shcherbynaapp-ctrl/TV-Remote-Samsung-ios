import SwiftUI

/// Finds TVs on the Wi-Fi, lists saved ones, and lets the person type an address.
struct DevicesView: View {
    @EnvironmentObject var model: AppModel
    @StateObject private var discovery = TVDiscovery()
    @State private var manualAddress = ""
    @State private var showManual = false
    @State private var probing = false
    @State private var renaming: SavedTV?
    @State private var newName = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            NeonBackground()
            ScrollView {
                VStack(spacing: 20) {
                    header
                    Radar(active: discovery.isScanning, blips: discovery.found.count)
                        .frame(height: 150)

                    if !discovery.hasWiFi {
                        hint(icon: "wifi.slash", text: "Connect your iPhone to the same Wi-Fi as your TV, then search again.")
                    }

                    if !model.savedTVs.isEmpty {
                        section("Saved TVs") {
                            Text("Touch and hold a TV to rename or forget it.")
                                .font(.system(size: 12))
                                .foregroundStyle(Neon.muted)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            ForEach(model.savedTVs) { tv in
                                row(name: tv.name, detail: tv.model.isEmpty ? tv.host : "\(tv.model) · \(tv.host)",
                                    selected: tv.host == model.current?.host) { model.select(tv) }
                                .contextMenu {
                                    Button {
                                        newName = tv.name
                                        renaming = tv
                                    } label: {
                                        Label("Rename", systemImage: "pencil")
                                    }
                                    Button(role: .destructive) { withAnimation(.spring()) { model.forget(tv) } } label: {
                                        Label("Forget this TV", systemImage: "trash")
                                    }
                                }
                                .transition(.asymmetric(insertion: .scale(scale: 0.9).combined(with: .opacity),
                                                        removal: .move(edge: .leading).combined(with: .opacity)))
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
        .alert(Text("Rename TV"), isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
            TextField(text: $newName) { Text("Name") }
            Button("Save") {
                if let tv = renaming { model.rename(tv, to: newName) }
                renaming = nil
            }
            Button("Cancel", role: .cancel) { renaming = nil }
        }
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
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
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

                    Button(action: connectManual) {
                        if probing {
                            ProgressView().tint(Neon.cyan)
                        } else {
                            Text("Connect").font(.system(size: 16, weight: .semibold))
                        }
                    }
                    .buttonStyle(GlassKeyStyle(height: 48))
                    .fixedSize(horizontal: true, vertical: false)
                    .frame(minWidth: 96)
                    .disabled(!TVDiscovery.isValidAddress(manualAddress) || probing)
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
        probing = true
        Task {
            let found = await TVDiscovery.probe(host, timeout: 3)
            probing = false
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
                        .minimumScaleFactor(0.8)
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

/// Sweeping radar while the search runs: a turning beam, rings that pulse
/// outward and blips that light up as the beam passes them.
private struct Radar: View {
    let active: Bool
    let blips: Int

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 60, paused: !active || Motion.reduced)) { context in
            let t = Clock.t(context.date)
            let angle = (t / 2.6).truncatingRemainder(dividingBy: 1) * 360
            ZStack {
                ForEach(0..<3) { i in
                    Circle()
                        .stroke(Neon.cyan.opacity(0.14 + Double(i) * 0.05), lineWidth: 1)
                        .frame(width: CGFloat(60 + i * 45), height: CGFloat(60 + i * 45))
                }
                if active {
                    // The beam: a thin bright edge with a fading tail behind it.
                    Circle()
                        .fill(AngularGradient(
                            gradient: Gradient(stops: [
                                .init(color: Neon.cyan.opacity(0), location: 0),
                                .init(color: Neon.cyan.opacity(0), location: 0.72),
                                .init(color: Neon.cyan.opacity(0.42), location: 0.995),
                                .init(color: Neon.cyan.opacity(0), location: 1)
                            ]),
                            center: .center))
                        .frame(width: 150, height: 150)
                        .rotationEffect(.degrees(angle))
                    ForEach(0..<2) { i in
                        let phase = ((t + Double(i) * 0.9) / 1.8).truncatingRemainder(dividingBy: 1)
                        Circle()
                            .stroke(Neon.magenta.opacity(0.7 * (1 - phase)), lineWidth: 1.5)
                            .frame(width: 60, height: 60)
                            .scaleEffect(1 + phase * 1.5)
                    }
                    ForEach(0..<blips, id: \.self) { i in
                        let a = Double(i) * 137.5 + 40
                        let r = CGFloat(38 + (i * 17) % 30)
                        let lit = max(0, 1 - ((angle - a).truncatingRemainder(dividingBy: 360) + 360)
                            .truncatingRemainder(dividingBy: 360) / 180)
                        Circle()
                            .fill(Neon.ok)
                            .frame(width: 7, height: 7)
                            .shadow(color: Neon.ok, radius: 6)
                            .opacity(0.35 + 0.65 * lit)
                            .offset(x: r * cos(a * .pi / 180), y: r * sin(a * .pi / 180))
                    }
                }
                Image(systemName: "tv")
                    .font(.system(size: 26, weight: .medium))
                    .foregroundStyle(Neon.gradient)
                    .shadow(color: Neon.cyan.opacity(0.6), radius: 10)
                    .scaleEffect(active ? 1 + 0.06 * sin(t * 3) : 1)
            }
        }
        .accessibilityHidden(true)
    }
}
