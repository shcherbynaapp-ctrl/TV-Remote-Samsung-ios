import SwiftUI

/// A short note shown at the top of the screen for a moment.
struct Toast: Equatable, Identifiable {
    let id = UUID()
    let icon: String
    let text: String
}

struct SavedTV: Codable, Identifiable, Hashable {
    var id: String { host }
    var name: String
    var host: String
    var model: String = ""
}

/// App state: saved TVs, the live connection and every command sent to the TV.
final class AppModel: ObservableObject {
    enum Connection: Equatable {
        case idle
        case connecting
        case waitingForApproval
        case connected
        case denied
        case failed
    }

    @Published var connection: Connection = .idle
    @Published var savedTVs: [SavedTV] = []
    @Published var current: SavedTV?
    @Published var apps: [TVApp] = TVApp.popular
    @Published var appsFromTV = false
    @Published var keyboardOpenOnTV = false
    /// Text already in the TV's open text field, when the TV reports it.
    @Published var textOnTV = ""
    /// The phone keyboard sheet; it opens by itself when a text field opens on the TV.
    @Published var showKeyboard = false
    /// Short message at the top of the screen ("Opening YouTube", "Muted").
    @Published var toast: Toast?
    /// Goes up by one on the first successful connection to a TV: a little neon burst.
    @Published var celebrate = 0
    /// The "can't reach the TV" card; it can be closed without changing the state.
    @Published var showFailure = false
    /// Texts sent before, newest first, for one-tap reuse.
    @Published var recentTexts: [String] { didSet { defaults.set(recentTexts, forKey: "recentTexts") } }
    /// Apps pinned to the top of the Apps tab (by app ID).
    @Published var pinnedApps: [String] { didSet { defaults.set(pinnedApps, forKey: "pinnedApps") } }

    @Published var showDevices = false
    @Published var showSettings = false
    @Published var showReview = false
    @Published var onboarded: Bool { didSet { defaults.set(onboarded, forKey: "onboarded") } }

    /// Touchpad sensitivity from 0 (slow) to 1 (fast).
    @Published var sensitivity: Double { didSet { defaults.set(sensitivity, forKey: "sensitivity") } }
    @Published var hapticsOn: Bool { didSet { defaults.set(hapticsOn, forKey: "haptics") } }

    private(set) var sessionPresses = 0
    private var session: SamsungSession?
    private let defaults = UserDefaults.standard
    private var retries = 0

    init() {
        onboarded = defaults.bool(forKey: "onboarded")
        sensitivity = defaults.object(forKey: "sensitivity") as? Double ?? 0.5
        hapticsOn = defaults.object(forKey: "haptics") as? Bool ?? true
        recentTexts = defaults.stringArray(forKey: "recentTexts") ?? []
        pinnedApps = defaults.stringArray(forKey: "pinnedApps") ?? []
        if let data = defaults.data(forKey: "savedTVs"),
           let list = try? JSONDecoder().decode([SavedTV].self, from: data) {
            savedTVs = list
        }
        if let host = defaults.string(forKey: "currentHost") {
            current = savedTVs.first { $0.host == host }
        }
        if let scene = ScreenshotMode.scene { setUpScreenshot(scene) }
    }

    var isConnected: Bool { connection == .connected }

    // MARK: Devices

    func select(_ tv: SavedTV) {
        savedTVs.removeAll { $0.host == tv.host }
        savedTVs.insert(tv, at: 0)
        current = tv
        persist()
        showDevices = false
        connect()
    }

    func forget(_ tv: SavedTV) {
        savedTVs.removeAll { $0.host == tv.host }
        defaults.removeObject(forKey: tokenKey(tv.host))
        if current?.host == tv.host {
            disconnect()
            current = nil
        }
        persist()
    }

    func rename(_ tv: SavedTV, to name: String) {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, let index = savedTVs.firstIndex(where: { $0.host == tv.host }) else { return }
        savedTVs[index].name = clean
        if current?.host == tv.host { current?.name = clean }
        persist()
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(savedTVs) { defaults.set(data, forKey: "savedTVs") }
        defaults.set(current?.host, forKey: "currentHost")
    }

    private func tokenKey(_ host: String) -> String { "token.\(host)" }

    // MARK: Connection

    func connect() {
        guard !ScreenshotMode.isOn else { return }
        guard let tv = current else { showDevices = true; return }
        session?.stop()
        connection = .connecting
        let session = SamsungSession(host: tv.host, token: defaults.string(forKey: tokenKey(tv.host)))
        session.onStatus = { [weak self] status in self?.handle(status) }
        session.onToken = { [weak self] token in self?.defaults.set(token, forKey: self?.tokenKey(tv.host) ?? "") }
        session.onApps = { [weak self] apps in
            guard let self else { return }
            withAnimation(.spring()) {
                self.apps = self.sorted(apps)
                self.appsFromTV = true
            }
        }
        session.onKeyboard = { [weak self] open in self?.keyboardChanged(open) }
        session.onKeyboardText = { [weak self] text in self?.textOnTV = text }
        self.session = session
        session.start()
    }

    func reconnectIfNeeded() {
        switch connection {
        case .idle, .failed: if current != nil { connect() }
        default: break
        }
    }

    func disconnect() {
        session?.stop()
        session = nil
        if !ScreenshotMode.isOn { connection = .idle }
    }

    private func handle(_ status: SamsungSession.Status) {
        switch status {
        case .connecting:
            if connection != .waitingForApproval { connection = .connecting }
        case .waitingForApproval:
            withAnimation(.spring()) { connection = .waitingForApproval }
            AppAnalytics.log("tv_approval_shown")
        case .connected:
            retries = 0
            showFailure = false
            withAnimation(.spring()) { connection = .connected }
            Haptics.success()
            if let host = current?.host, !defaults.bool(forKey: "celebrated.\(host)") {
                defaults.set(true, forKey: "celebrated.\(host)")
                celebrate += 1
            }
            AppAnalytics.log("tv_connected")
            scheduleReviewPrompt()
        case .denied:
            withAnimation(.spring()) { connection = .denied }
            Haptics.error()
            AppAnalytics.log("tv_denied")
        case .disconnected:
            if connection == .connected && retries < 2 {
                retries += 1
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in self?.connect() }
            } else {
                withAnimation(.spring()) {
                    connection = .failed
                    showFailure = true
                }
                Haptics.error()
                AppAnalytics.log("tv_unreachable")
            }
        }
    }

    /// Pinned apps first, then popular ones, then the rest alphabetically.
    func sorted(_ apps: [TVApp]) -> [TVApp] {
        let order = TVApp.popular.map(\.name)
        let pinned = pinnedApps
        return apps.sorted { a, b in
            let pa = pinned.contains(a.id), pb = pinned.contains(b.id)
            if pa != pb { return pa }
            let ia = order.firstIndex(of: a.name) ?? Int.max
            let ib = order.firstIndex(of: b.name) ?? Int.max
            return ia != ib ? ia < ib : a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
        }
    }

    // MARK: Commands

    func press(_ key: SamsungKey) {
        if hapticsOn { Haptics.tap() }
        session?.send(key)
        countPress()
    }

    /// Hold: the TV repeats the key itself until it gets Release.
    func hold(_ key: SamsungKey, began: Bool) {
        if began, hapticsOn { Haptics.hold() }
        session?.send(key, action: began ? .press : .release)
        if began { countPress() }
    }

    /// One touchpad step, with a lighter haptic than a key press.
    func swipe(_ key: SamsungKey) {
        if hapticsOn { Haptics.tick() }
        session?.send(key)
        countPress()
    }

    func sendText(_ text: String) {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        if hapticsOn { Haptics.success() }
        session?.sendText(clean)
        recentTexts.removeAll { $0 == clean }
        recentTexts.insert(clean, at: 0)
        if recentTexts.count > 8 { recentTexts.removeLast(recentTexts.count - 8) }
        show(Toast(icon: "paperplane.fill", text: String(localized: "Sent to TV")))
        AppAnalytics.log("text_sent")
    }

    func clearRecentTexts() { recentTexts = [] }

    func open(_ app: TVApp) {
        if hapticsOn { Haptics.tap() }
        session?.launch(app)
        show(Toast(icon: "play.tv", text: String(format: String(localized: "Opening %@"), app.name)))
        AppAnalytics.log("app_opened", ["app": app.name])
    }

    func togglePin(_ app: TVApp) {
        if let index = pinnedApps.firstIndex(of: app.id) {
            pinnedApps.remove(at: index)
        } else {
            pinnedApps.insert(app.id, at: 0)
        }
        Haptics.tick()
        withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) { apps = sorted(apps) }
    }

    /// The TV opened or closed its on-screen keyboard.
    private func keyboardChanged(_ open: Bool) {
        withAnimation(.spring()) { keyboardOpenOnTV = open }
        if open {
            textOnTV = ""
            if defaults.object(forKey: "autoKeyboard") as? Bool ?? true, !showDevices, !showSettings {
                showKeyboard = true
                Haptics.tick()
            }
        } else if showKeyboard {
            showKeyboard = false
        }
    }

    /// Shake the iPhone to mute or unmute the TV (if turned on in Settings).
    func shook() {
        guard isConnected, defaults.bool(forKey: "shakeToMute") else { return }
        press(.mute)
        show(Toast(icon: "speaker.slash.fill", text: String(localized: "Mute")))
    }

    func show(_ toast: Toast) {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { self.toast = toast }
        let id = toast.id
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { [weak self] in
            guard self?.toast?.id == id else { return }
            withAnimation(.easeOut(duration: 0.3)) { self?.toast = nil }
        }
    }

    func refreshApps() {
        session?.requestInstalledApps()
    }

    /// The app came back from the background: a new visit, so key presses
    /// for the rating prompt are counted from zero again.
    func startNewVisit() {
        sessionPresses = 0
    }

    private func countPress() {
        sessionPresses += 1
        if sessionPresses == ReviewPolicy.pressesBeforePrompt { maybeShowReview() }
    }

    // MARK: Rating

    private func scheduleReviewPrompt() {
        // If the person is not pressing much, ask a little later anyway.
        DispatchQueue.main.asyncAfter(deadline: .now() + 25) { [weak self] in self?.maybeShowReview() }
    }

    private func maybeShowReview() {
        guard isConnected, !showReview, !showDevices, !showSettings, ReviewPolicy.shouldPrompt else { return }
        ReviewPolicy.markShown()
        AppAnalytics.log("review_prompt_shown")
        withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) { showReview = true }
    }

    // MARK: Screenshots

    private func setUpScreenshot(_ scene: String) {
        let tv = SavedTV(name: "Living Room TV", host: "192.168.1.42", model: "QE55Q80C")
        savedTVs = [tv, SavedTV(name: "Bedroom TV", host: "192.168.1.57", model: "UE43CU7100")]
        current = tv
        onboarded = scene != "onboarding"
        connection = scene == "approval" ? .waitingForApproval : .connected
        showDevices = scene == "devices"
        showSettings = scene == "settings"
        apps = TVApp.popular
    }
}
