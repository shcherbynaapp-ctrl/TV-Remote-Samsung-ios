import SwiftUI

/// Three short pages on first launch, then the TV search.
struct OnboardingView: View {
    @EnvironmentObject var model: AppModel
    @State private var page = 0

    private struct Page {
        let icon: String
        let title: LocalizedStringKey
        let text: LocalizedStringKey
    }

    private let pages: [Page] = [
        Page(icon: "av.remote",
             title: "Your TV, in your pocket",
             text: "A fast remote for Samsung Smart TVs with Tizen. Buttons, touchpad, apps and typing."),
        Page(icon: "wifi",
             title: "Same Wi-Fi, no setup",
             text: "Keep your iPhone and TV on the same Wi-Fi. The app finds the TV by itself. Allow local network access when iOS asks."),
        Page(icon: "checkmark.shield",
             title: "Allow once on the TV",
             text: "The first time, your TV asks whether to allow “TV Remote”. Select Allow with the TV’s remote and you’re set.")
    ]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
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
                    PageView(icon: pages[index].icon, title: pages[index].title, text: pages[index].text,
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
            .padding(.bottom, 24)

            Button {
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
    }

    private func finish() {
        AppAnalytics.log("onboarding_finished", ["page": page])
        model.onboarded = true
        if model.current == nil { model.showDevices = true }
    }
}

private struct PageView: View {
    let icon: String
    let title: LocalizedStringKey
    let text: LocalizedStringKey
    let active: Bool
    @State private var float = false

    var body: some View {
        VStack(spacing: 26) {
            Spacer(minLength: 10)
            ZStack {
                ForEach(0..<3) { i in
                    Circle()
                        .stroke(i % 2 == 0 ? Neon.cyan.opacity(0.25) : Neon.magenta.opacity(0.25), lineWidth: 1)
                        .frame(width: CGFloat(150 + i * 60), height: CGFloat(150 + i * 60))
                        .scaleEffect(float ? 1.04 : 0.96)
                }
                RoundedRectangle(cornerRadius: 40, style: .continuous)
                    .fill(Neon.panel)
                    .overlay(RoundedRectangle(cornerRadius: 40, style: .continuous).stroke(Neon.gradient, lineWidth: 1.5))
                    .frame(width: 140, height: 140)
                    .shadow(color: Neon.cyan.opacity(0.4), radius: 30)
                Image(systemName: icon)
                    .font(.system(size: 60, weight: .light))
                    .foregroundStyle(Neon.gradient)
                    .symbolEffect(.pulse, options: .repeating, isActive: active && !Motion.reduced)
            }
            .offset(y: float ? -8 : 8)
            .scaleEffect(active ? 1 : 0.85)
            .opacity(active ? 1 : 0.4)
            .animation(.spring(response: 0.6, dampingFraction: 0.75), value: active)
            .frame(height: 290)

            VStack(spacing: 12) {
                Text(title)
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundStyle(Neon.ink)
                    .multilineTextAlignment(.center)
                Text(text)
                    .font(.system(size: 17))
                    .foregroundStyle(Neon.muted)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 30)
            .frame(maxWidth: 520)
            .offset(y: active ? 0 : 20)
            .opacity(active ? 1 : 0)
            .animation(.spring(response: 0.6, dampingFraction: 0.8).delay(0.08), value: active)
            Spacer(minLength: 10)
        }
        .onAppear {
            guard !Motion.reduced else { return }
            withAnimation(.easeInOut(duration: 3).repeatForever(autoreverses: true)) { float = true }
        }
    }
}
