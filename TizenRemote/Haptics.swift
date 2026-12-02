import UIKit

/// Taps and buzzes. Strength is chosen in Settings: 0 soft, 1 medium, 2 strong.
enum Haptics {
    static var enabled: Bool { UserDefaults.standard.object(forKey: "haptics") as? Bool ?? true }
    static var strength: Int { UserDefaults.standard.object(forKey: "hapticStrength") as? Int ?? 1 }

    private static let soft = UIImpactFeedbackGenerator(style: .soft)
    private static let light = UIImpactFeedbackGenerator(style: .light)
    private static let medium = UIImpactFeedbackGenerator(style: .medium)
    private static let selection = UISelectionFeedbackGenerator()

    static func tap() {
        guard enabled else { return }
        switch strength {
        case 0: soft.impactOccurred(intensity: 0.7)
        case 2: medium.impactOccurred()
        default: light.impactOccurred()
        }
    }

    /// Light tick for touchpad steps.
    static func tick() {
        guard enabled else { return }
        selection.selectionChanged()
    }

    static func hold() {
        guard enabled else { return }
        UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
    }

    static func success() {
        guard enabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func error() {
        guard enabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.error)
    }
}
