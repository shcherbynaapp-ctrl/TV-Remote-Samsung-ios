import Foundation
#if canImport(FirebaseCore)
import FirebaseCore
#endif
#if canImport(FirebaseAnalytics)
import FirebaseAnalytics
#endif
#if canImport(FirebaseCrashlytics)
import FirebaseCrashlytics
#endif

/// Firebase Analytics and Crashlytics (crash reports), started only when GoogleService-Info.plist is in the app.
/// The TestFlight workflow downloads that file at build time, so it is never
/// stored in the public repository, and local builds simply run without analytics.
enum AppAnalytics {
    private(set) static var isEnabled = false

    static func start() {
        #if canImport(FirebaseCore)
        guard !ScreenshotMode.isOn else { return }
        guard Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil else {
            print("[Firebase] off: GoogleService-Info.plist is not in the app (only TestFlight builds get it)")
            return
        }
        FirebaseApp.configure()
        #if canImport(FirebaseCrashlytics)
        Crashlytics.crashlytics().setCrashlyticsCollectionEnabled(true)
        #endif
        isEnabled = true
        print("[Firebase] on: app id \(FirebaseApp.app()?.options.googleAppID ?? "?")")
        #else
        print("[Firebase] off: the Firebase SDK is not linked into this build")
        #endif
    }

    static func log(_ event: String, _ parameters: [String: Any]? = nil) {
        #if canImport(FirebaseAnalytics)
        guard isEnabled else { return }
        Analytics.logEvent(event, parameters: parameters)
        #endif
    }
}
