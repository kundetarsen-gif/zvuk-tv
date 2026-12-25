import Foundation
import SwiftUI

enum Config {
    static let baseURL = URL(string: "http://192.168.1.88:47394")!
    static let requestTimeout: TimeInterval = 15
    static let flacFallbackTimeoutSeconds: UInt64 = 30
    static let appVersion = "2.1"
    static let preferFlacStorageKey = "preferFlac"
    static let backgroundPlaybackStorageKey = "backgroundPlayback"
}

enum AppTheme {
    static let background = Color(hex: 0x000000)
    static let surface = Color(hex: 0x141416)
    static let surfaceCard = Color(hex: 0x1C1C1E)
    static let surfaceElevated = Color(hex: 0x242426)
    static let rowFocused = Color(hex: 0x1F1F22)
    static let miniPlayerBackground = Color(hex: 0x1A1A1C)
    static let accent = Color(hex: 0x3EE27F)
    static let textPrimary = Color.white
    static let textSecondary = Color(hex: 0x8E8E93)
    static let badgeHiFiStart = Color(hex: 0xD8F36B)
    static let badgeHiFiEnd = Color(hex: 0x9FE870)
    static let badgeMP3 = Color(hex: 0x3A3A3C)
    static let badgeLive = Color(hex: 0xE53935)
    static let placeholderStart = Color(hex: 0x143324)
    static let placeholderEnd = Color(hex: 0x0E1210)

    static let coverGradients: [(Color, Color, Color)] = [
        (Color(hex: 0x36D97A), Color(hex: 0x1F8F57), Color(hex: 0x104A2E)), // зелёный
        (Color(hex: 0x5B7CFF), Color(hex: 0x3A4FCC), Color(hex: 0x1D2870)), // синий
        (Color(hex: 0x45B7E8), Color(hex: 0x247CB0), Color(hex: 0x123C5C)), // голубой
        (Color(hex: 0xFF7B6B), Color(hex: 0xD44F47), Color(hex: 0x6E2424)), // коралловый
        (Color(hex: 0xB87BFF), Color(hex: 0x7A49C9), Color(hex: 0x3E2070)), // фиолетовый
        (Color(hex: 0xB5E853), Color(hex: 0x72AD2B), Color(hex: 0x365912)), // лаймовый
        (Color(hex: 0xFF9F43), Color(hex: 0xD16B1F), Color(hex: 0x6B300C)), // оранжевый
        (Color(hex: 0x3CD1C2), Color(hex: 0x1D8C85), Color(hex: 0x0E4745)), // бирюзовый
        (Color(hex: 0xF06292), Color(hex: 0xB83268), Color(hex: 0x5C1634))  // розово-малиновый
    ]
}

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let red = Double((hex >> 16) & 0xFF) / 255.0
        let green = Double((hex >> 8) & 0xFF) / 255.0
        let blue = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }

    init?(hexString: String) {
        var cleaned = hexString.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("#") {
            cleaned.removeFirst()
        }
        guard cleaned.count == 6, let value = UInt32(cleaned, radix: 16) else {
            return nil
        }
        self.init(hex: value)
    }
}
