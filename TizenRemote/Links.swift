import Foundation

/// Public pages of the app (GitHub Pages), also used in App Store Connect.
enum Links {
    static let site = URL(string: "https://shcherbynaapp-ctrl.github.io/TV-Remote-Samsung-ios/")!
    static let support = URL(string: "https://shcherbynaapp-ctrl.github.io/TV-Remote-Samsung-ios/support/")!
    static let privacy = URL(string: "https://shcherbynaapp-ctrl.github.io/TV-Remote-Samsung-ios/privacy/")!

    /// Apple ID of the app in App Store Connect (App Information → Apple ID).
    static let appStoreID = "6841985774"
    /// Opens the App Store straight on the "Write a Review" screen.
    static let writeReview = URL(string: "https://apps.apple.com/app/id\(appStoreID)?action=write-review")!
}
