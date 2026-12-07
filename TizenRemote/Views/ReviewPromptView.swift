import SwiftUI
import StoreKit

/// When to ask for a rating.
///
/// First on the 2nd launch, once the remote is connected and has been used a
/// little. "Not now" postpones it with growing gaps (3, 6, 10 launches, at
/// least a day apart); after the 4th "Not now" we stop asking.
/// Any star opens Apple's own rating sheet: low ratings are not filtered out.
///
/// iOS doesn't tell the app whether its rating sheet actually appeared (it
/// silently skips it after 3 times a year or if the person already rated),
/// so "Rate" is never taken as proof of a rating. It only pauses the prompt:
/// we may ask again in a later app version, at least 4 months later.
enum ReviewPolicy {
    private static let launchesKey = "launchCount"
    private static let doneKey = "reviewDone"
    private static let nextKey = "reviewNextLaunch"
    private static let askedKey = "reviewAsked"
    private static let lastKey = "reviewLastShown"
    private static let ratedAtKey = "reviewRatedAt"
    private static let ratedVersionKey = "reviewRatedVersion"
    private static let gaps = [3, 6, 10]
    private static let pauseAfterRate: TimeInterval = 120 * 24 * 3600

    /// Key presses in one session before asking.
    static let pressesBeforePrompt = 10

    private static var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }

    static func registerLaunch() {
        let d = UserDefaults.standard
        d.set(d.integer(forKey: launchesKey) + 1, forKey: launchesKey)
        // Older builds stopped for good after "Rate", even if no sheet showed.
        // Turn that into the pause above (a stop after 4× "Not now" stays).
        if d.bool(forKey: doneKey) && d.integer(forKey: askedKey) <= gaps.count {
            d.set(false, forKey: doneKey)
            d.set(Date(), forKey: ratedAtKey)
            d.set("", forKey: ratedVersionKey)
        }
    }

    static var shouldPrompt: Bool {
        if ScreenshotMode.isOn { return false }
        let d = UserDefaults.standard
        guard !d.bool(forKey: doneKey) else { return false }
        if let rated = d.object(forKey: ratedAtKey) as? Date {
            guard Date().timeIntervalSince(rated) >= pauseAfterRate,
                  d.string(forKey: ratedVersionKey) != appVersion else { return false }
        }
        let next = d.object(forKey: nextKey) as? Int ?? 2
        guard d.integer(forKey: launchesKey) >= next else { return false }
        if let last = d.object(forKey: lastKey) as? Date, Date().timeIntervalSince(last) < 20 * 3600 { return false }
        return true
    }

    static func markShown() { UserDefaults.standard.set(Date(), forKey: lastKey) }

    static func postpone() {
        let d = UserDefaults.standard
        let asked = d.integer(forKey: askedKey)
        d.set(asked + 1, forKey: askedKey)
        if asked >= gaps.count {
            d.set(true, forKey: doneKey)
        } else {
            d.set(d.integer(forKey: launchesKey) + gaps[asked], forKey: nextKey)
        }
    }

    /// The person tapped "Rate". We can't know if they really rated, so pause
    /// the prompt instead of switching it off forever.
    static func rateTapped() {
        let d = UserDefaults.standard
        d.set(Date(), forKey: ratedAtKey)
        d.set(appVersion, forKey: ratedVersionKey)
        d.set(0, forKey: askedKey)
    }
}

struct ReviewPromptView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.requestReview) private var requestReview
    @State private var shown = false
    @State private var chosen = 0
    @State private var wave = 0

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(shown ? 0.5 : 0)
                .ignoresSafeArea()
                .onTapGesture(perform: later)

            VStack(spacing: 16) {
                ZStack {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(Neon.panel)
                        .frame(width: 72, height: 72)
                        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Neon.gradient, lineWidth: 1.5))
                        .shadow(color: Neon.magenta.opacity(0.4), radius: 18)
                    Image(systemName: "av.remote")
                        .font(.system(size: 32, weight: .medium))
                        .foregroundStyle(Neon.gradient)
                }
                .scaleEffect(shown ? 1 : 0.6)

                VStack(spacing: 6) {
                    Text("Enjoying TV Remote?")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundStyle(Neon.ink)
                    Text("A quick rating helps a small team keep improving the app.")
                        .font(.system(size: 14))
                        .foregroundStyle(Neon.muted)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }

                HStack(spacing: 12) {
                    ForEach(1...5, id: \.self) { i in
                        let lit = i <= max(wave, chosen)
                        Button {
                            Haptics.tap()
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) { chosen = i }
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { rate() }
                        } label: {
                            Image(systemName: "star.fill")
                                .font(.system(size: 32))
                                .foregroundStyle(lit ? Color(red: 1, green: 0.82, blue: 0.25) : Color.white.opacity(0.12))
                                .shadow(color: lit ? Color.yellow.opacity(0.55) : .clear, radius: 8)
                                .scaleEffect(i == chosen ? 1.25 : (lit ? 1.05 : 0.92))
                                .frame(width: 44, height: 44)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text("\(i) stars"))
                    }
                }
                .animation(.spring(response: 0.35, dampingFraction: 0.55), value: wave)

                Button(action: rate) { Text("Rate the app") }
                    .buttonStyle(NeonButtonStyle())

                Button(action: later) {
                    Text("Not now")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Neon.muted)
                        .frame(minHeight: 44)
                }
            }
            .padding(22)
            .frame(maxWidth: 460)
            .background(GlassSurface(pressed: false, cornerRadius: 30))
            .padding(.horizontal, 14)
            .padding(.bottom, 10)
            .offset(y: shown ? 0 : 420)
        }
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.82)) { shown = true }
            guard !Motion.reduced else { return }
            // Light the stars one by one to draw the eye.
            for i in 1...5 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35 + Double(i) * 0.08) { wave = i }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) { wave = 0 }
        }
    }

    private func rate() {
        AppAnalytics.log("review_rate", ["stars": chosen])
        ReviewPolicy.rateTapped()
        close()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { requestReview() }
    }

    private func later() {
        AppAnalytics.log("review_later")
        ReviewPolicy.postpone()
        close()
    }

    private func close() {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.9)) {
            shown = false
            model.showReview = false
        }
    }
}
