import SwiftUI

@main
struct TizenRemoteApp: App {
    @StateObject private var model = AppModel()
    @Environment(\.scenePhase) private var scenePhase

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
            case .active: if model.onboarded { model.reconnectIfNeeded() }
            case .background: model.disconnect()
            default: break
            }
        }
    }
}
