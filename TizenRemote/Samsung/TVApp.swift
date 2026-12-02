import SwiftUI

/// A Tizen app that can be launched on the TV.
struct TVApp: Identifiable, Hashable {
    /// Tizen application ID, for example 111299001912 for YouTube.
    let id: String
    let name: String
    /// Tizen sends `app_type` 2 for web apps (opened with DEEP_LINK) and 4 for native apps.
    let isNative: Bool

    var actionType: String { isNative ? "NATIVE_LAUNCH" : "DEEP_LINK" }

    /// Two letters shown on the tile.
    var short: String {
        let words = name.split(separator: " ").filter { !$0.isEmpty }
        if words.count >= 2 { return String(words[0].prefix(1) + words[1].prefix(1)).uppercased() }
        return String(name.prefix(2))
    }

    /// Brand-free gradient picked from the name, so every app gets a stable colour.
    var colors: [Color] {
        let palettes: [[Color]] = [
            [Color(red: 0.0, green: 0.9, blue: 1.0), Color(red: 0.05, green: 0.2, blue: 0.45)],
            [Color(red: 1.0, green: 0.17, blue: 0.84), Color(red: 0.3, green: 0.04, blue: 0.4)],
            [Color(red: 0.55, green: 0.4, blue: 1.0), Color(red: 0.12, green: 0.06, blue: 0.35)],
            [Color(red: 0.2, green: 1.0, blue: 0.6), Color(red: 0.03, green: 0.25, blue: 0.2)],
            [Color(red: 1.0, green: 0.55, blue: 0.2), Color(red: 0.35, green: 0.08, blue: 0.1)]
        ]
        let sum = name.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        return palettes[sum % palettes.count]
    }

    /// Popular apps shown before the TV has sent its own list of installed apps.
    static let popular: [TVApp] = [
        TVApp(id: "111299001912", name: "YouTube", isNative: false),
        TVApp(id: "3201907018807", name: "Netflix", isNative: false),
        TVApp(id: "3201910019365", name: "Prime Video", isNative: false),
        TVApp(id: "3201901017640", name: "Disney+", isNative: false),
        TVApp(id: "3201807016597", name: "Apple TV", isNative: false),
        TVApp(id: "3201606009684", name: "Spotify", isNative: false)
    ]
}
