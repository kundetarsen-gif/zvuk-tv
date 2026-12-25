import Foundation
import SwiftUI

enum Config {
    static let baseURL = URL(string: "http://192.168.1.88:47394")!
    static let requestTimeout: TimeInterval = 15
    static let flacFallbackTimeoutSeconds: UInt64 = 30
    static let appVersion = "1.1"
    static let preferFlacStorageKey = "preferFlac"
}

enum AppTheme {
    static let background = Color(hex: 0x0E1210)
    static let surface = Color(hex: 0x161D19)
    static let surfaceElevated = Color(hex: 0x1E2822)
    static let accent = Color(hex: 0x3EE27F)
    static let textPrimary = Color.white
    static let textSecondary = Color.white.opacity(0.65)
    static let badgeFlac = Color(hex: 0x3EE27F)
    static let badgeMP3 = Color(hex: 0xF5C542)
    static let badgeLive = Color(hex: 0xE53935)
    static let placeholderBackground = Color(hex: 0x163324)
}

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let red = Double((hex >> 16) & 0xFF) / 255.0
        let green = Double((hex >> 8) & 0xFF) / 255.0
        let blue = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }
}
