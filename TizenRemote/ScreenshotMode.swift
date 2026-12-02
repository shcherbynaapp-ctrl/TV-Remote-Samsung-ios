import Foundation

/// Debug-only mode for taking App Store screenshots in the simulator without a TV.
/// Started with the launch argument `-screenshotScene <scene>`, where scene is
/// remote, touchpad, apps, more, devices, approval or onboarding.
/// Release builds never turn it on.
enum ScreenshotMode {
    static let scene: String? = {
        #if DEBUG
        return UserDefaults.standard.string(forKey: "screenshotScene")
        #else
        return nil
        #endif
    }()

    static var isOn: Bool { scene != nil }
}
