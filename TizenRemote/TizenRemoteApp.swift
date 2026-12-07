import SwiftUI

@main
struct TizenRemoteApp: App {
    @StateObject private var model = AppModel()
    @Environment(\.scenePhase) private var scenePhase
    @State private var wasInBackground = false

    init() {
        AppAnalytics.start()
        ReviewPolicy.registerLaunch()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .preferredColorScheme(.dark)
                .tint(Neon.cyan)
        }
        .onChange(of: scenePhase) { phase in
            // The TV drops idle sockets; reconnect when the app comes back.
            switch phase {
            case .active:
                // Coming back from the background counts as a new launch for
                // the rating prompt (cold starts are counted in init).
                if wasInBackground {
                    wasInBackground = false
                    ReviewPolicy.registerLaunch()
                    model.startNewVisit()
                }
                if model.onboarded { model.reconnectIfNeeded() }
            case .background:
                wasInBackground = true
                model.disconnect()
            default: break
            }
        }
    }
}
